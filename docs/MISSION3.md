# Mission 3 : le réseau

Dans le datacenter, la base n'était joignable que depuis le serveur web, derrière un pare-feu. Sur AWS, Logisud attend au moins le même niveau d'isolement, et la plateforme doit survivre à la perte d'une zone de disponibilité.

**État :** construit en OpenTofu dans [`infra/`](../infra/README.md). `tofu apply` crée tout le schéma : répartiteur de charge dans Public a et b, serveurs d'application dans App a et App b (depuis la mission 4, un groupe Auto Scaling de 2 à 6 serveurs), base RDS PostgreSQL principale dans Data a et son réplica dans Data b. `tofu destroy` supprime tout.

## Le schéma

Trois étages de sous-réseaux (public, application, base), doublés dans deux zones de disponibilité. Chaque étage ne parle qu'à celui du dessous, et la base n'a aucune route vers internet.

```mermaid
flowchart TB
    internet(["Internet"])

    subgraph vpc["VPC logisud · 10.20.0.0/22"]
        direction TB
        igw["Internet gateway"]
        subgraph za["Zone a · us-east-1a"]
            direction TB
            pa["Public a · 10.20.0.0/27<br/>Répartiteur de charge, NAT"]
            aa["App a · 10.20.1.0/26<br/>Serveurs de l'application"]
            da[("Data a · 10.20.2.0/28<br/>Base PostgreSQL")]
        end
        subgraph zb["Zone b · us-east-1b"]
            direction TB
            pb["Public b · 10.20.0.32/27<br/>Répartiteur de charge"]
            ab["App b · 10.20.1.64/26<br/>Serveurs de l'application"]
            dbb[("Data b · 10.20.2.16/28<br/>Base PostgreSQL")]
        end
    end

    internet -->|"TCP 80"| igw
    igw --> pa
    igw --> pb
    pa -->|"HTTP, depuis sg-alb"| aa
    pb -->|"HTTP, depuis sg-alb"| ab
    aa -->|"TCP 5432, depuis sg-app"| da
    ab -->|"TCP 5432, depuis sg-app"| dbb

    classDef data fill:#e6f1fb,stroke:#185fa5,stroke-width:2px,color:#0c447c
    class da,dbb data
```

Aucune flèche ne va d'internet vers l'étage App ou l'étage Data : ces chemins n'existent pas. L'administration passe par Session Manager, sans aucun port d'administration ouvert.

## Lire le schéma

**Internet.** Les utilisateurs de Logisud entrent dans AWS par l'internet gateway, l'équivalent du routeur de bordure relié à l'opérateur. Seul le web (TCP 80) est autorisé à entrer.

**Le VPC `10.20.0.0/22`.** Le réseau privé de Logisud chez AWS, isolé des autres clients, avec 1 024 adresses. C'est l'équivalent du réseau complet du datacenter.

**Les zones a et b.** Deux datacenters AWS physiquement séparés, avec une alimentation et un réseau distincts. Tout est en double pour survivre à la perte d'une zone.

**Les trois étages, l'équivalent de trois VLAN :**

| Étage | Plages (zone a / zone b) | Adresses utilisables | Ce qui s'y trouve | Route vers internet |
| --- | --- | --- | --- | --- |
| Public | `10.20.0.0/27` / `10.20.0.32/27` | 27 | Répartiteur de charge, NAT | Dans les deux sens, par l'internet gateway |
| App | `10.20.1.0/26` / `10.20.1.64/26` | 59 | Serveurs de l'application | En sortie seulement, par la NAT, pour télécharger Docker et l'image |
| Data | `10.20.2.0/28` / `10.20.2.16/28` | 11 | Base PostgreSQL | Aucune, ni dans un sens ni dans l'autre |
| Réserve, non créée | `10.20.3.0/24` | 251 | Besoins futurs : cache, endpoints privés, VPN | – |

**Les flux autorisés.** Chaque groupe de sécurité (un pare-feu porté par chaque machine) n'accepte que le groupe de l'étage précédent :

| Groupe de sécurité | Porté par | Entrée autorisée | Depuis |
| --- | --- | --- | --- |
| `sg-alb` | Le répartiteur de charge | TCP 80 | `0.0.0.0/0` (internet) |
| `sg-app` | Chaque serveur de l'application | HTTP (port de l'application) | `sg-alb` uniquement |
| `sg-db` | La base | TCP 5432 | `sg-app` uniquement |

La source d'une règle est un autre groupe de sécurité et non une plage d'adresses : un serveur ajouté par l'Auto Scaling, avec une nouvelle IP, accède à la base sans changer les règles. En défense en profondeur, une NACL sur les sous-réseaux Data peut n'accepter le port 5432 que depuis `10.20.1.0/25`, qui couvre exactement les deux sous-réseaux App.

## Pourquoi ces tailles

AWS réserve 5 adresses par sous-réseau, et la taille d'un sous-réseau ne change plus après sa création : la marge va à l'étage qui grandit.

| Étage | Besoin à venir | Taille retenue |
| --- | --- | --- |
| Public | Le répartiteur de charge (mission 4) : AWS exige au moins un /27 avec 8 adresses libres, plus 1 adresse pour la NAT | /27, le minimum imposé par AWS |
| App | Jusqu'à 6 serveurs (le Learner Lab plafonne à 9 instances). Si une zone tombe, tout le groupe se reporte sur l'autre, et il double pendant un remplacement : 12 adresses. S'ajoutent une Lambda dans le VPC (mission 5) et 3 endpoints Session Manager si la NAT est supprimée : environ 17 | /26, avec de la marge pour la production |
| Data | RDS : 1 adresse, 2 avec un réplica, le double pendant une mise à jour blue/green : 4 au plus | /28, la plus petite taille autorisée par AWS |
| VPC | 224 adresses utilisées sur 1 024 | /22, avec la réserve `10.20.3.0/24` |

Le 3e octet garde un sens : 0 pour le public, 1 pour l'application, 2 pour la base, 3 en réserve.

## Deux scénarios

**Une agence ouvre l'application.**

1. La requête HTTP entre par l'internet gateway et arrive au répartiteur de charge, dans l'étage public.
2. Le répartiteur choisit un serveur en bonne santé, dans la zone a ou b, et lui transmet la requête, autorisée car elle vient de `sg-alb`.
3. Le serveur interroge la base sur le port 5432, autorisé car il porte `sg-app`.
4. La réponse remonte par le même chemin : les groupes de sécurité sont stateful, le retour passe sans règle supplémentaire.

**La zone a tombe.**

- Le répartiteur, présent aussi dans Public b, continue de recevoir le trafic.
- Les serveurs de App b continuent de répondre, et l'Auto Scaling en lance d'autres dans App b.
- La base : le Learner Lab interdit le Multi-AZ. On la restaure depuis une sauvegarde dans Data b, prêt pour ça. En production, on activerait le Multi-AZ.
- La NAT : avec une seule NAT dans la zone a, les serveurs déjà lancés répondent toujours, mais les nouveaux ne peuvent plus télécharger l'image. Une NAT par zone évite ce problème, pour environ 1 $ de plus par jour.

## Le rapprochement avec le datacenter

| Datacenter | AWS |
| --- | --- |
| Le réseau du site, avec son plan d'adressage | Le VPC `10.20.0.0/22` |
| Un VLAN (DMZ, serveurs, base) | Un sous-réseau, limité à une zone et sans broadcast |
| Le routeur inter-VLAN et ses tables | Les tables de routage, associées à chaque sous-réseau |
| Le lien opérateur ou le routeur de bordure | L'internet gateway |
| La NAT/PAT du pare-feu pour les sorties | La NAT gateway |
| Le pare-feu stateful entre zones | Les groupes de sécurité, portés par chaque carte réseau (micro-segmentation) |
| Les ACL stateless sur une interface de routeur | Les NACL, appliquées sur chaque sous-réseau |
| Le bastion ou jump host | Session Manager |
| Deux salles ou deux sites | Deux zones de disponibilité |

## Questions ouvertes

- La plage du datacenter de Logisud n'est pas connue. `10.20.0.0/22` ne doit pas la chevaucher, sinon un VPN entre les deux deviendrait impossible pendant la migration (mission 8).
- Une NAT ou une NAT par zone : arbitrage entre coût et résistance à la perte d'une zone, à trancher en équipe. Le code crée une seule NAT, dans la zone a ; `nat_per_zone = true` en crée une par zone.

## Vérifier sur la plateforme

Après `tofu apply` dans `infra/` :

```bash
curl -fsS "$(tofu output -raw app_url)/api/stats"       # l'application répond par le répartiteur, 500 livraisons
eval "$(tofu output -raw list_servers_command)"         # les serveurs du groupe, répartis sur les deux zones
tofu output db_endpoint db_replica_endpoint              # base principale (Data a) et réplica (Data b)
tofu output subnets                                      # les six sous-réseaux et leurs plages
aws ec2 describe-route-tables --filters Name=tag:Name,Values=logisud-data \
  --query 'RouteTables[].Routes[].DestinationCidrBlock'  # étage Data : seulement la route locale 10.20.0.0/22
```
