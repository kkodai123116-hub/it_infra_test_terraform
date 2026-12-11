# 自分の環境の設定を書くファイルです。
# project_name は必ず自分の値に変えてください（例：aws-exam-yamada）。
# バケット名は全AWSアカウントで一意のため、本番の "aws-exam" のままでは作れません。
project_name = "aws-exam-yourname"

# リージョン。通常は東京のままで構いません。
region = "ap-northeast-1"

# allowed_exams（結果保存を許可する問題集）と presign_expires_seconds（署名の有効期限）は
# variables.tf に既定値があり、通常はここに書く必要はありません。
