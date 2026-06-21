output "alb_dns_name" {
  description = "URL of the load balancer"
  value       = "http://${aws_lb.main.dns_name}"
}

output "instance_ids" {
  value = aws_instance.app[*].id
}
