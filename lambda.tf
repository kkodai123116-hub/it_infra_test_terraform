resource "local_file" "lambda_source" {

  filename = "${path.module}/issue_url.py"

  content = <<PYTHON
import json
import boto3
import os
import re
from datetime import datetime

s3 = boto3.client("s3")

# 許可する exam（問題集）だけに限定する。一覧は Terraform の変数 allowed_exams から
# 環境変数 ALLOWED_EXAMS（カンマ区切り）で渡される。環境変数が無い場合は既定値を使う。
ALLOWED_EXAMS = set(filter(None, os.environ.get("ALLOWED_EXAMS", "infra-exam,human-skill").split(",")))

# caseId は機械的に決まる値（q01〜q70、case01 など）なので英数字・ハイフン・アンダースコアのみ。
CASE_ID_PATTERN = re.compile(r"^[A-Za-z0-9_\-]{1,32}$")


def _valid_user_id(user_id):
    """userId（実施者名）の検証。日本語の名前は許可し、キー階層を壊す文字だけを弾く。"""
    if not user_id or len(user_id) > 64:
        return False
    if user_id.strip() != user_id:
        return False
    if user_id in (".", ".."):
        return False
    # "/" や "\" が入ると results/{exam}/{userId}/ の階層が崩れる。制御文字も不可。
    if any(c in user_id for c in ("/", "\\")):
        return False
    if any(ord(c) < 32 for c in user_id):
        return False
    return True


def _error(status, message):
    return {
        "statusCode": status,
        "headers": {
            "Content-Type": "application/json"
        },
        "body": json.dumps({"error": message})
    }


def lambda_handler(event, context):

    params = event.get("queryStringParameters") or {}

    user_id = params.get("userId", "test")

    case_id = params.get("caseId", "case01")

    exam = params.get("exam", "human-skill")

    # --- 入力検証（ここが今回の追加分） ---
    if exam not in ALLOWED_EXAMS:
        return _error(400, "許可されていない exam です")

    if not CASE_ID_PATTERN.match(case_id or ""):
        return _error(400, "caseId の形式が正しくありません")

    if not _valid_user_id(user_id):
        return _error(400, "userId の形式が正しくありません")

    bucket = os.environ["BUCKET_NAME"]

    timestamp = datetime.utcnow().strftime(
        "%Y%m%d%H%M%S"
    )

    key = (
        f"results/"
        f"{exam}/"
        f"{user_id}/"
        f"{case_id}_{timestamp}.json"
    )

    put_url = s3.generate_presigned_url(
        "put_object",
        Params={
            "Bucket": bucket,
            "Key": key,
            "ContentType": "application/json"
        },
        ExpiresIn=int(os.environ.get("PRESIGN_EXPIRES_SECONDS", "300"))
    )

    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json"
        },
        "body": json.dumps({
            "putUrl": put_url,
            "userId": user_id,
            "caseId": case_id,
            "exam": exam,
            "key": key
        })
    }
PYTHON
}

data "archive_file" "lambda_zip" {

  depends_on = [
    local_file.lambda_source
  ]

  type        = "zip"
  source_file = local_file.lambda_source.filename
  output_path = "${path.module}/lambda.zip"
}

resource "aws_lambda_function" "issue_url" {

  function_name = "${var.project_name}-presigned-url"

  role = aws_iam_role.lambda_role.arn

  runtime = "python3.13"

  handler = "issue_url.lambda_handler"

  filename = data.archive_file.lambda_zip.output_path

  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  environment {
    variables = {
      BUCKET_NAME             = aws_s3_bucket.storage.bucket
      ALLOWED_EXAMS           = join(",", var.allowed_exams)
      PRESIGN_EXPIRES_SECONDS = tostring(var.presign_expires_seconds)
    }
  }
}

resource "aws_lambda_function_url" "url" {

  function_name = aws_lambda_function.issue_url.function_name

  authorization_type = "NONE"

  cors {

    allow_origins = [
      local.website_origin,
      "http://localhost"
    ]

    allow_methods = [
      "GET"
    ]

    allow_headers = [
      "*"
    ]

    max_age = 300
  }
}

resource "aws_lambda_permission" "function_url_invoke" {

  statement_id = "FunctionURLAllowInvokeAction"

  action = "lambda:InvokeFunctionUrl"

  function_name = aws_lambda_function.issue_url.function_name

  principal = "*"

  function_url_auth_type = "NONE"
}

resource "aws_lambda_permission" "invoke_function" {

  statement_id = "FunctionURLAllowInvokeFunction"

  action = "lambda:InvokeFunction"

  function_name = aws_lambda_function.issue_url.function_name

  principal = "*"
}
