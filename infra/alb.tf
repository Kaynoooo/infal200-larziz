# Le répartiteur de charge, dans l'étage Public des deux zones : la seule entrée depuis internet.
# Son adresse DNS ne change pas, même quand le serveur derrière lui est remplacé ou redémarré.

resource "aws_lb" "app" {
  name               = "logisud"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [aws_subnet.this["public-a"].id, aws_subnet.this["public-b"].id]

  tags = {
    Name = "logisud"
  }
}

resource "aws_lb_target_group" "app" {
  name                 = "logisud-app"
  port                 = local.app_port
  protocol             = "HTTP"
  vpc_id               = aws_vpc.main.id
  deregistration_delay = 30

  # Un serveur ne reçoit du trafic que s'il est prêt, base comprise (/health/ready).
  health_check {
    path                = "/health/ready"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "logisud-app"
  }
}

# Les deux serveurs, App a et App b : le répartiteur alterne entre eux.
resource "aws_lb_target_group_attachment" "app" {
  for_each = aws_instance.app

  target_group_arn = aws_lb_target_group.app.arn
  target_id        = each.value.id
  port             = local.app_port
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
