# otel-demo

[OpenTelemetryデモ](https://opentelemetry.io/ja/docs/demo/)をEKS上で試すためのデモプロジェクトです。

## デプロイ手順

### 1. TerraformでEKSを作成

以下のコマンドを実行します。リソース作成時、ローカルバックエンドが使用されます。
```
cd tf
terraform init
terraform plan
terraform apply
```

### 2. EKSクラスタへの接続
以下のドキュメントに従ってkubectlおよびAWS CLIのインストールされた端末からEKS clusterに対して接続できるようにします。

https://docs.aws.amazon.com/ja_jp/eks/latest/userguide/create-kubeconfig.html

なお、EKSは以下の設定で作成されます。
- 作成先リージョン: ap-northeast-1
- クラスター名: otel-demo
- EKS Auto Mode: 有効

### 3. ingressClassの作成

以下のコマンドを実行してingressClassを作成します。
```
kubectl apply -f eks/alb-ingressclassparams.yaml
kubectl apply -f eks/alb-ingressclass.yaml
```

### 4. OpenTelemetryデモのデプロイ

OpenTelemetryデモのHelmチャートを使用してデモアプリをデプロイします。<br />
Helmがインストールされていない場合は[こちら](https://helm.sh/ja/docs/intro/install/)を参照してインストールします。

以下のコマンドを実行してリリースを作成します。
```
helm repo add open-telemetry https://open-telemetry.github.io/opentelemetry-helm-charts
helm install my-otel-demo open-telemetry/opentelemetry-demo
```

Ingressを使用してクラスタ外部からアクセスしたい場合、以下のようにvaluesを適用します。
```
helm upgrade my-otel-demo open-telemetry/opentelemetry-demo　-f opentelemetry-demo/Values.yaml
```

### 5. デモアプリへのアクセス

Ingressを使ってアプリをクラスタ外部に公開した場合、以下のURLでデモアプリの各サービスにアクセスできます。

```
Web store: http://<ALBのFQDN>/
Grafana: http://<ALBのFQDN>/grafana/
Load Generator UI: http://<ALBのFQDN>/loadgen/
Jaeger UI: http://<ALBのFQDN>/jaeger/ui/
Flagd configurator UI: http://<ALBのFQDN>/feature
```