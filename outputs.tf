output "website_url" {
  value = local.website_origin
}

output "lambda_function_url" {
  value = aws_lambda_function_url.url.function_url
}