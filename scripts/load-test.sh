#!/usr/bin/env bash
# Mission 4 : test de charge de la plateforme et mesure de son élasticité.
#
# Envoie du travail processeur au répartiteur de charge pendant LOAD_MINUTES, puis continue
# d'observer le groupe Auto Scaling jusqu'à ce qu'il revienne à sa taille minimale.
# Toutes les 30 secondes, une ligne : heure, secondes écoulées, phase, serveurs voulus,
# en service et sains, processeur moyen du groupe, temps de réponse de GET /api/stats.
# Le relevé complet est enregistré dans docs/mission4-load-test-<date>.csv.
#
# Prérequis : la plateforme tourne avec l'endpoint de charge ouvert :
#   cd infra && tofu apply -var load_test=true
# Usage, depuis la racine du dépôt :
#   bash scripts/load-test.sh [minutes de charge, 10 par défaut] [requêtes en parallèle, 8 par défaut]

set -euo pipefail

cd "$(dirname "$0")/.."

LOAD_MINUTES=${1:-10}
CONCURRENCY=${2:-8}
REQUEST_MS=2000          # chaque requête occupe un processeur pendant 2 s
SAMPLE_SECONDS=30
COOLDOWN_MAX_MINUTES=30  # au plus 30 min d'observation après la charge

url=$(tofu -chdir=infra output -raw app_url)
asg=$(tofu -chdir=infra output -raw asg_name)
tg=$(tofu -chdir=infra output -raw target_group_arn)
results="docs/mission4-load-test-$(date +%Y%m%d-%H%M).csv"
requests_log=$(mktemp)

code=$(curl -s -o /dev/null -w '%{http_code}' -X POST --max-time 15 "$url/api/load/cpu?duration_ms=10" || true)
if [ "$code" != "200" ]; then
  echo "POST /api/load/cpu répond $code : lancez d'abord, dans infra/, tofu apply -var load_test=true" >&2
  exit 1
fi

min=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
  --query 'AutoScalingGroups[0].MinSize' --output text | tr -d '\r')

# Un « client » qui enchaîne les requêtes de calcul jusqu'à la fin de la charge.
worker() {
  while [ "$(date +%s)" -lt "$load_end" ]; do
    curl -s -o /dev/null -w '%{http_code}\n' --max-time 60 -X POST \
      "$url/api/load/cpu?duration_ms=$REQUEST_MS" >> "$requests_log" || echo "000" >> "$requests_log"
  done
}

# Une mesure : état du groupe Auto Scaling, cibles saines, processeur moyen, temps de réponse.
sample() {
  read -r desired in_service < <(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
    --query 'AutoScalingGroups[0].[DesiredCapacity, length(Instances[?LifecycleState==`InService`])]' \
    --output text | tr -d '\r')
  healthy=$(aws elbv2 describe-target-health --target-group-arn "$tg" \
    --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy'])" --output text | tr -d '\r')
  cpu=$(aws cloudwatch get-metric-statistics --namespace AWS/EC2 --metric-name CPUUtilization \
    --dimensions Name=AutoScalingGroupName,Value="$asg" \
    --start-time "$(date -u -d '-4 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" \
    --period 60 --statistics Average \
    --query 'sort_by(Datapoints,&Timestamp)[-1].Average' --output text | tr -d '\r')
  [[ "$cpu" =~ ^[0-9.]+$ ]] && cpu=$(printf '%.0f' "$cpu") || cpu="-"
  stats_ms=$(curl -s -o /dev/null -w '%{http_code} %{time_total}' --max-time 10 "$url/api/stats" \
    | awk '{ if ($1 == 200) printf "%.0f", $2 * 1000; else print "erreur-" $1 }')
}

start=$(date +%s)
load_end=$(( start + LOAD_MINUTES * 60 ))
pids=()
trap 'kill "${pids[@]}" 2>/dev/null || true; rm -f "$requests_log"' EXIT

echo "Charge : $CONCURRENCY requêtes en parallèle, $REQUEST_MS ms de calcul chacune, pendant $LOAD_MINUTES min"
echo "Groupe $asg, minimum $min serveurs. Relevé : $results"
echo
for _ in $(seq 1 "$CONCURRENCY"); do
  worker &
  pids+=($!)
done

echo "heure,secondes,phase,voulus,en_service,sains,cpu_moyen_pct,api_stats_ms" > "$results"
printf '%-8s %6s  %-6s %7s %10s %6s %5s %12s\n' heure sec phase voulus en_service sains cpu api_stats_ms

phase=charge
first_scale_out=""; max_desired=$min; max_desired_at=""; all_healthy_at=""; back_to_min_at=""
while true; do
  sample
  now=$(date +%s); t=$(( now - start ))
  [ "$now" -ge "$load_end" ] && phase=retour
  echo "$(date +%H:%M:%S),$t,$phase,$desired,$in_service,$healthy,$cpu,$stats_ms" >> "$results"
  printf '%-8s %6s  %-6s %7s %10s %6s %5s %12s\n' "$(date +%H:%M:%S)" "$t" "$phase" "$desired" "$in_service" "$healthy" "$cpu" "$stats_ms"

  if [ -z "$first_scale_out" ] && [ "$desired" -gt "$min" ]; then first_scale_out=$t; fi
  if [ "$desired" -gt "$max_desired" ]; then max_desired=$desired; max_desired_at=$t; all_healthy_at=""; fi
  if [ -z "$all_healthy_at" ] && [ "$desired" -gt "$min" ] && [ "$healthy" -ge "$max_desired" ]; then all_healthy_at=$t; fi
  if [ "$phase" = retour ] && [ "$desired" -le "$min" ] && [ "$in_service" -le "$min" ]; then
    back_to_min_at=$t
    break
  fi
  [ "$now" -ge $(( load_end + COOLDOWN_MAX_MINUTES * 60 )) ] && break
  sleep "$SAMPLE_SECONDS"
done

total=$(wc -l < "$requests_log")
ok=$(grep -c '^200$' "$requests_log" || true)
echo
echo "Résumé"
echo "  Requêtes de calcul envoyées : $total, dont $ok réussies (HTTP 200)"
echo "  Premier serveur demandé par l'Auto Scaling : ${first_scale_out:-jamais} s après le début"
echo "  Taille maximale : $max_desired serveurs, demandée à ${max_desired_at:-–} s ; tous sains à ${all_healthy_at:-–} s"
if [ -n "$back_to_min_at" ]; then
  echo "  Retour à $min serveurs : $back_to_min_at s après le début, soit $(( back_to_min_at - LOAD_MINUTES * 60 )) s après la fin de la charge"
else
  echo "  Pas revenu à $min serveurs après $COOLDOWN_MAX_MINUTES min d'observation"
fi
echo "  Relevé : $results"
