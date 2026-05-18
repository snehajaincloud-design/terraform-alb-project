data "aws_vpc" "default" {
 default = true
}
data "aws_subnets" "default" {
filter  {
 name = "vpc-id"
 values = [data.aws_vpc.default.id]
 }
}
resource "aws_launch_template" "it" {
 name_prefix = "${var.env}-template"
image_id =  var.image_id
instance_type = var.instance_type
key_name =  var.key_name
vpc_security_group_ids = [ var.vpc_security_group_id]
user_data =  base64encode(<<-EOF
#!/bin/bash
apt update -y
apt install apache2 -y
systemctl start apache2 
systemctl enable apache2
echo "hello from the TERRAFORM" > /var/www/html/index.html
EOF
)
}
resource "aws_lb_target_group" "tg" {
 name = "${var.env}-tg"
port = 80
protocol = "HTTP"
vpc_id = data.aws_vpc.default.id
}
resource "aws_lb" "alb" {
 name = "${var.env}-alb"
 internal = false
load_balancer_type = "application"
security_groups =  [var.vpc_security_group_id]
 subnets = data.aws_subnets.default.ids
}
resource "aws_lb_listener" "listener"{
load_balancer_arn = aws_lb.alb.arn
port = 80
protocol = "HTTP"
default_action {
type = "forward"
target_group_arn = aws_lb_target_group.tg.arn
 }
}
resource "aws_autoscaling_group" "asg" {
name = "${var.env}-asg"
desired_capacity =2
max_size = 3
min_size = 1
vpc_zone_identifier = data.aws_subnets.default.ids
target_group_arns = [aws_lb_target_group.tg.arn]

launch_template {
id = aws_launch_template.it.id
version = "$Latest"
 }
tag {
key = "Name"
value ="${var.env}-server"
propagate_at_launch = true
 }
}
output "alb_dns_name" {
 value = aws_lb.alb.dns_name
}
