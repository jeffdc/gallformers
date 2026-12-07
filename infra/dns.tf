# Route53 DNS for gallformers.org and gallformers.com.
#
# After applying, update nameservers at Namecheap to the values in the
# "nameservers_org" and "nameservers_com" outputs, then wait for propagation.

# -----------------------------------------------------------------------------
# Hosted Zones
# -----------------------------------------------------------------------------

resource "aws_route53_zone" "org" {
  name = "gallformers.org"

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }
}

resource "aws_route53_zone" "com" {
  name = "gallformers.com"

  tags = {
    Project   = var.project
    ManagedBy = "opentofu"
  }
}

# -----------------------------------------------------------------------------
# Apex domains → CloudFront (ALIAS records)
# -----------------------------------------------------------------------------
# Route53 ALIAS records work at the zone apex.

resource "aws_route53_record" "org_apex" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "gallformers.org"
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.v2.domain_name
    zone_id                = aws_cloudfront_distribution.v2.hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "com_apex" {
  zone_id = aws_route53_zone.com.zone_id
  name    = "gallformers.com"
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.v2.domain_name
    zone_id                = aws_cloudfront_distribution.v2.hosted_zone_id
    evaluate_target_health = false
  }
}

# IPv6 ALIAS records for the apex domains.
resource "aws_route53_record" "org_apex_aaaa" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "gallformers.org"
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.v2.domain_name
    zone_id                = aws_cloudfront_distribution.v2.hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "com_apex_aaaa" {
  zone_id = aws_route53_zone.com.zone_id
  name    = "gallformers.com"
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.v2.domain_name
    zone_id                = aws_cloudfront_distribution.v2.hosted_zone_id
    evaluate_target_health = false
  }
}

# -----------------------------------------------------------------------------
# www → CloudFront
# -----------------------------------------------------------------------------

resource "aws_route53_record" "org_www" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "www.gallformers.org"
  type    = "CNAME"
  ttl     = 600
  records = [aws_cloudfront_distribution.v2.domain_name]
}

resource "aws_route53_record" "com_www" {
  zone_id = aws_route53_zone.com.zone_id
  name    = "www.gallformers.com"
  type    = "CNAME"
  ttl     = 600
  records = [aws_cloudfront_distribution.v2.domain_name]
}

# -----------------------------------------------------------------------------
# ACM Certificate Validation
# -----------------------------------------------------------------------------
# Dynamically creates the CNAME records needed for ACM DNS validation.

locals {
  # Build a map of validation options keyed by domain name.
  # Each ACM cert domain needs one CNAME record for validation.
  acm_validation_options = {
    for opt in aws_acm_certificate.v2.domain_validation_options :
    opt.domain_name => {
      name    = opt.resource_record_name
      type    = opt.resource_record_type
      value   = opt.resource_record_value
      zone_id = endswith(opt.domain_name, ".com") ? aws_route53_zone.com.zone_id : aws_route53_zone.org.zone_id
    }
  }
}

resource "aws_route53_record" "acm_validation" {
  for_each = local.acm_validation_options

  zone_id = each.value.zone_id
  name    = each.value.name
  type    = each.value.type
  ttl     = 300
  records = [each.value.value]
}

# -----------------------------------------------------------------------------
# Email for gallformers.org (A2 Hosting cPanel, server mi3-ss2.a2hosting.com)
# -----------------------------------------------------------------------------
# The apex points at CloudFront, so mail gets its own host name rather than
# cPanel's default of the bare domain. cPanel's Email Routing for the domain
# must be set to "Local Mail Exchanger".

locals {
  a2_mail_ip = "68.66.200.197"
}

resource "aws_route53_record" "org_mail" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "mail.gallformers.org"
  type    = "A"
  ttl     = 3600
  records = [local.a2_mail_ip]
}

resource "aws_route53_record" "org_mx" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "gallformers.org"
  type    = "MX"
  ttl     = 3600
  records = ["10 mail.gallformers.org."]
}

# Route53 allows one TXT record set per name: any other apex TXT value (site
# verifications and the like) belongs in this resource too. cPanel suggests
# "+mx +a" as well, but the apex A record is CloudFront, so the IP stands in.
resource "aws_route53_record" "org_apex_txt" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "gallformers.org"
  type    = "TXT"
  ttl     = 3600
  records = ["v=spf1 ip4:${local.a2_mail_ip} include:spf.a2hosting.com ~all"]
}

# The key, from cPanel's Email Deliverability page, is longer than a TXT
# string's 255 characters, so it is split into two strings with \"\".
resource "aws_route53_record" "org_dkim" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "default._domainkey.gallformers.org"
  type    = "TXT"
  ttl     = 3600
  records = ["v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA9Whgx9AobrXsAknL3rYvPfVbGGZxqiqTlRaJO7uU9cXrXVPsKU1v2jBqdejoK1I1XnriNRI+6yD446/P7ccyd4Xng+gkEaqKnFQgM6XH6tvY2lAR0uTPJNu2Ujz9yYJF0lmcZ4+YFvNM5jqd51xr8VfY/3JZYrfrin4GKNGlVVoz+W1VL9+tbPX3xTDd9kHxD\"\"q1Rl0XJ8eprsMQbEew/aP4DbOnG5FYKjILW4x7DMN+/PtuEXPXWm+eTD7VpZYimgEm2b2hg8mOL8+Ge8bT6dSerbbaG0HtK4YOEsXhEXhclf0YPQ2hHB++R9Ie3y2q9FwUEMFBjTzFBs5+n8RTnQQIDAQAB;"]
}

# Monitoring only for now; move to p=quarantine once mail is known to pass.
resource "aws_route53_record" "org_dmarc" {
  zone_id = aws_route53_zone.org.zone_id
  name    = "_dmarc.gallformers.org"
  type    = "TXT"
  ttl     = 3600
  records = ["v=DMARC1; p=none; rua=mailto:dmarc@gallformers.org"]
}

# -----------------------------------------------------------------------------
# gallformers.com sends and receives no mail
# -----------------------------------------------------------------------------
# A null MX, an SPF that authorizes no one, and a rejecting DMARC policy, so
# the domain can't be spoofed.

resource "aws_route53_record" "com_null_mx" {
  zone_id = aws_route53_zone.com.zone_id
  name    = "gallformers.com"
  type    = "MX"
  ttl     = 3600
  records = ["0 ."]
}

resource "aws_route53_record" "com_apex_txt" {
  zone_id = aws_route53_zone.com.zone_id
  name    = "gallformers.com"
  type    = "TXT"
  ttl     = 3600
  records = ["v=spf1 -all"]
}

resource "aws_route53_record" "com_dmarc" {
  zone_id = aws_route53_zone.com.zone_id
  name    = "_dmarc.gallformers.com"
  type    = "TXT"
  ttl     = 3600
  records = ["v=DMARC1; p=reject"]
}
