# Pandora K-pop

## 本番環境（AWS） / Production on AWS

Laravel 10 アプリを AWS にデプロイしています。インフラはすべて Terraform で管理し、`main` へのプッシュで GitHub Actions が自動デプロイします。

- **Compute:** EC2 (Docker) · **DB:** MySQL 8 (Docker on EC2, separate EBS volume, daily backups to S3) · **Storage:** S3 · **CDN/HTTPS:** CloudFront
- **CI/CD:** GitHub Actions → ECR → SSM Run Command（OIDC 認証、アクセスキー不使用）
- **IaC:** Terraform（[`infra/`](infra)）
- 手順書 / Step-by-step guide: [docs/aws-deploy-guide.md](docs/aws-deploy-guide.md)

```
Visitor ─HTTPS─▶ CloudFront ─▶ EC2 (Docker: Laravel + MySQL) ─▶ EBS / S3 backups
                     └─ /storage/* ─▶ S3 (images)
git push ─▶ GitHub Actions ─OIDC─▶ ECR ─▶ SSM ─▶ EC2
```

## ローカル開発


## インストール方法
```
git clone https://github.com/Loonaken/pandora-kpop.git

cd pandora-kpop

composer update
```

## .envをもらう

```
cp .env.example .env
```

## sailのエイリアスを登録

~/.zshrcに下記を追記

```
alias sail='[ -f sail ] && bash sail || bash vendor/bin/sail'
```

## sailを起動
```
sail up -d
```
## アプリケーションキーの生成

```
sail artisan key:generate
```

## シンボリックリンクの作成
```
sail artisan storage:link
```

## データベースのマイグレーション＋シードデータの挿入
```
sail artisan migrate:refresh --seed

```


## フロントエンドのビルド
```
sail npm install
sail npm run dev
```

これで

http://localhost

にアクセスして、表示確認してください。

