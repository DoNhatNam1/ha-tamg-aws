# Web Application Firewall.

resource "aws_wafv2_web_acl" "example" {
  name        = "example-waf-acl"
  description = "WAF for ALB"
  scope       = "REGIONAL"
  default_action {
    allow {}
  }
  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "exampleWAF"
    sampled_requests_enabled   = true
  }
  rule {
    name     = "BlockSpecificIPs"
    priority = 0
    action {
      block {}
    }
    statement {
      ip_set_reference_statement {
        arn = aws_wafv2_ip_set.blocklist.arn
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "BlockSpecificIPs"
      sampled_requests_enabled   = true
    }
  }
  rule {
    name     = "AWS-AWSManagedRulesCommonRuleSet"
    priority = 1
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "AWSCommonRules"
      sampled_requests_enabled   = true
    }
  }
}

resource "aws_wafv2_ip_set" "blocklist" {
  name               = "blocklist"
  scope              = "REGIONAL"
  ip_address_version = "IPV4"
  addresses          = ["1.2.3.4/32", "5.6.7.8/32"] # Thay bằng IP bạn muốn chặn
}

resource "aws_wafv2_web_acl_association" "example" {
  resource_arn = aws_lb.your_alb.arn
  web_acl_arn  = aws_wafv2_web_acl.example.arn
}
