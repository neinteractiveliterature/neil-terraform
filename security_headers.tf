# Strict-Transport-Security for the CloudFront distributions. The Intercode assets distributions need CORS headers too,
# so their policy (modules/intercode_deployment/assets_bucket.tf) repeats it.
resource "aws_cloudfront_response_headers_policy" "security_headers" {
  name    = "security-headers"
  comment = "Strict-Transport-Security"

  security_headers_config {
    strict_transport_security {
      access_control_max_age_sec = 63072000
      include_subdomains         = true
      preload                    = true
      override                   = true
    }
  }
}
