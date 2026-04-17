provider "aws" {
  region = "us-east-1"
}

# =========================
# SQS (ya lo tenías)
# =========================
resource "aws_sqs_queue" "queue" {
  name = "hello-queue-terraform"
}

# =========================
# IAM ROLE para Lambda
# =========================
resource "aws_iam_role" "lambda_role" {
  name = "lambda_terraform_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })
}

# =========================
# Permisos básicos (logs)
# =========================
resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# =========================
# Lambda
# =========================
resource "aws_lambda_function" "hello_lambda" {
  function_name = "hello-lambda-terraform"
  handler       = "index.handler"
  runtime       = "nodejs18.x"

  filename         = "lambda.zip"
  source_code_hash = filebase64sha256("lambda.zip")

  role = aws_iam_role.lambda_role.arn
}

#Agregando permisos a lambda para leer SQS

resource "aws_iam_role_policy_attachment" "lambda_sqs" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSQSFullAccess"
}

#Crear la conexión
resource "aws_lambda_event_source_mapping" "sqs_trigger" {
  event_source_arn = aws_sqs_queue.queue.arn
  function_name    = aws_lambda_function.hello_lambda.arn

  batch_size = 1
}

#Crear API para GW
resource "aws_apigatewayv2_api" "api" {
  name          = "hello-api-terraform"
  protocol_type = "HTTP"
}
#Integrar API con Lambda
resource "aws_apigatewayv2_integration" "lambda_integration" {
  api_id = aws_apigatewayv2_api.api.id

  integration_type = "AWS_PROXY"
  integration_uri  = aws_lambda_function.hello_lambda.invoke_arn
}
#Crear ruta de API
resource "aws_apigatewayv2_route" "route" {
  api_id    = aws_apigatewayv2_api.api.id
  route_key = "GET /hello"

  target = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}
#Crear Stage para API
resource "aws_apigatewayv2_stage" "stage" {
  api_id      = aws_apigatewayv2_api.api.id
  name        = "$default"
  auto_deploy = true
}
#Permitir que API Gateway invoque Lambda
resource "aws_lambda_permission" "api_gw" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.hello_lambda.function_name
  principal     = "apigateway.amazonaws.com"

  source_arn = "${aws_apigatewayv2_api.api.execution_arn}/*/*"
}