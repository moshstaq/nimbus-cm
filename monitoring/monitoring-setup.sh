#!/usr/bin/env bash
# Install kube-prometheus-stack on AKS.
# Dashboards stay internal (ClusterIP); access them with kubectl port-forward.
set -euo pipefail

# ---- config ----
NS="monitoring"
RELEASE="kps"
CHART="prometheus-community/kube-prometheus-stack"
CHART_VERSION="95.0.0"   
: "${CHART_VERSION:?Set CHART_VERSION to a current chart version first}"

echo "[1/5] Add/update Helm repo"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update
helm repo update

echo "[2/5] Install/upgrade kube-prometheus-stack"
helm upgrade --install "${RELEASE}" "${CHART}" \
  --namespace "${NS}" --create-namespace \
  --version "${CHART_VERSION}" \
  --set grafana.adminPassword="$(openssl rand -hex 16)" \
  --set prometheus.prometheusSpec.retention=2d \
  --set kubeControllerManager.enabled=false \
  --set kubeScheduler.enabled=false \
  --set kubeEtcd.enabled=false \
  --wait --timeout 10m

echo "[3/5] Pods"
kubectl get pods -n "${NS}"

echo "[4/5] Services (ClusterIP - not publicly exposed)"
kubectl get svc -n "${NS}"

echo "[5/5] Grafana login"
echo "Username: admin"
echo "Password: $(kubectl get secret -n "${NS}" "${RELEASE}-grafana" -o jsonpath='{.data.admin-password}' | base64 -d)"

cat <<EOF

Access (run each in its own terminal):
  kubectl port-forward -n ${NS} svc/${RELEASE}-grafana 3000:80
  kubectl port-forward -n ${NS} svc/prometheus-operated 9090:9090
Then open http://localhost:3000 and http://localhost:9090
EOF