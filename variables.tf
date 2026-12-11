variable "project_name" {
  description = "プロジェクト名"
  type        = string
  default     = "aws-exam"
}

variable "region" {
  description = "AWSリージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "allowed_exams" {
  description = "署名付きURLの発行を許可する exam（問題集）の一覧。新しい問題集を足すときはここへ追加する"
  type        = list(string)
  default     = ["infra-exam", "human-skill"]
}

variable "presign_expires_seconds" {
  description = "署名付きURLの有効期限（秒）"
  type        = number
  default     = 300
}
