# Terraform 修正内容（実態との差分つき合わせ結果）

対象リポジトリ：it_infra_test_terraform（main ブランチの zip）
実施：2026-11-22／検証：terraform validate 合格、埋め込み Python のコンパイル確認済み

## 一番危険だった差分（必ず取り込んでください）

**lambda.tf に埋め込まれている Lambda のコードが、最初期の旧版のまま**でした。
旧版は `id`／`qid` パラメータを読み、CSV（text/csv）で `{qid}.csv` というキーに保存する仕様です。
このまま `terraform apply` すると、本日 Deploy した硬化版（exam／userId／caseId、JSON、入力チェック付き）が旧版に巻き戻り、問題集の「S3へ保存」が壊れます。

→ 修正版では、埋め込みコードを **Deploy 済みの硬化版そのもの**に差し替えました。これで apply してもコードは変わりません。

## 修正一覧

### lambda.tf
1. 埋め込みコード（local_file.lambda_source）を硬化版に差し替え
   - パラメータ：exam／userId／caseId（デフォルト human-skill／test／case01）
   - exam 許可リスト、caseId 形式チェック、userId 検証、ExpiresIn 3600→300、Content-Type application/json
2. 関数URLの CORS（aws_lambda_function_url.url）
   - allow_origins に `"http://localhost"` を追加（IIS での動作確認を継続するため）
   - `max_age = 300` を追加（CLI で設定した実態に合わせた）
   - ※次回 apply で、本番の許可オリジンは「*」から website バケット＋localhost の2つに絞まります（tf 本来の設計どおり）
3. 呼び出し許可（aws_lambda_permission）
   - 既存 `function_url_invoke`：実態に合わせて action を `lambda:InvokeFunctionUrl` に変更し、`function_url_auth_type = "NONE"` を追加
     （元の tf は Sid が FunctionURLAllowInvokeAction なのに action が InvokeFunction という不整合でした）
   - `invoke_function` を新規追加：Sid `FunctionURLAllowInvokeFunction`、action `lambda:InvokeFunction`（CLI で追加した実態分）

### s3.tf
4. 保存バケットの CORS（aws_s3_bucket_cors_configuration.storage）
   - allowed_origins に `"http://localhost"` を追加（Lambda 側と同じ理由）
   - ※実態側の現在値は未取得です。下記コマンドで確認してから apply してください

### 変更なし（実態と一致を確認）
- iam.tf：ロール、AWSLambdaBasicExecutionRole、aws-exam-s3-policy（GetObject＋PutObject／results/*）すべて実態どおり。GetObject を残す決定とも一致
- main.tf／variables.tf／outputs.tf：変更なし
- iam.tf の空白整形のみ terraform fmt で自動調整（意味の変更なし）

## apply の前に必要な作業

実態にだけ存在する許可（FunctionURLAllowInvokeFunction）は、先に state へ取り込まないと apply 時に「既に存在する」エラーになります。リポジトリのクローンで次を実行してください。

```
terraform import aws_lambda_permission.invoke_function aws-exam-presigned-url/FunctionURLAllowInvokeFunction
```

既存の `function_url_invoke` 側は action が変わるため、plan で再作成（destroy→create）と出る想定です。その間、関数URLの許可が一瞬外れますが、apply 内で即座に作り直されます。

あわせて、保存バケット CORS の実態確認（tf と違えば plan に差分が出ます）：

```
aws s3api get-bucket-cors --bucket aws-exam-storage
```

## 範囲外の気づき（今回は触っていません）

- website バケット（aws-exam-web）のバケットポリシーは、ダミーサイトの5ファイル（index.html／exam.html／common.js／questions-meta.js／questions-content.js）だけを公開する設定です。70問の問題集をこのバケットに載せる場合は、ポリシーに対象ファイルの追加が必要です
- Lambda の環境変数 `EXPIRES_HOURS = "48"` は、現行コード（旧版・硬化版とも）から参照されていません。実害はないので残してあります
- main.tf に backend 設定がないため、state は terraform を実行する場所のローカルにある前提です。実行場所が複数ある場合は state の置き場所に注意してください

## v2 での変更（2026-12-07、設定値の一元化）

「変数を1か所直したらすべてが従う」作りに改修した。挙動は v1（修正版）と同一。

- variables.tf に集約：project_name／region（既存）に加え、allowed_exams（デフォルトは
  infra-exam と human-skill）と presign_expires_seconds（デフォルト 300）を追加。
- main.tf に locals.website_origin を追加し、ウェブサイトのURLはここで1回だけ組み立てる。
  s3.tf の保存バケットCORS、lambda.tf の関数URL CORS、outputs.tf の website_url は
  すべてこの値を参照する。リージョン文字列の直書きは variables.tf のデフォルトのみになった。
- Lambda のコードは許可 exam と有効期限を環境変数（ALLOWED_EXAMS／PRESIGN_EXPIRES_SECONDS）
  から読む。環境変数が無い場合はコード内の既定値（現行値）で動く。
- 参照されていなかった環境変数 EXPIRES_HOURS="48" は削除した。
- 検証：terraform fmt／validate 合格（1.9.8）。埋め込み Python は boto3 スタブで動作確認
  （デフォルト環境で 200／対象外 exam で 400／有効期限 300、変数を変えると挙動が追随）。
- 注意：この v2 はファイルとして作成しただけで、GitHub への反映も本番への apply もしていない。
  既存環境に apply すると Lambda の環境変数が変わるため、関数が1回更新される（挙動は同じ）。
