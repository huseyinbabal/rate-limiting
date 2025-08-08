#!/bin/bash

set -e

echo "Setting up Tyk Open Source Gateway..."

# Create namespace
echo "Creating tyk namespace..."
kubectl create namespace tyk --dry-run=client -o yaml | kubectl apply -f -

# Install Redis (required for Tyk gateway)
echo "Installing Redis..."
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update

helm upgrade --install tyk-redis bitnami/redis \
  --namespace tyk \
  --set auth.enabled=false \
  --set master.persistence.enabled=true \
  --set master.persistence.size=4Gi \
  --set replica.replicaCount=0

# Wait for Redis to be ready
echo "Waiting for Redis to be ready..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=redis -n tyk --timeout=300s

# Install Tyk Open Source Gateway
echo "Installing Tyk Open Source Gateway..."
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: tyk-gateway
  namespace: tyk
  labels:
    app: tyk-gateway
spec:
  replicas: 1
  selector:
    matchLabels:
      app: tyk-gateway
  template:
    metadata:
      labels:
        app: tyk-gateway
    spec:
      containers:
      - name: tyk-gateway
        image: tykio/tyk-gateway:latest
        ports:
        - containerPort: 8080
        env:
        - name: TYK_GW_STORAGE_TYPE
          value: "redis"
        - name: TYK_GW_STORAGE_HOST
          value: "tyk-redis-master.tyk.svc.cluster.local"
        - name: TYK_GW_STORAGE_PORT
          value: "6379"
        - name: TYK_GW_STORAGE_DATABASE
          value: "0"
        - name: TYK_GW_SECRET
          value: "352d20ee67be67f6340b4c0605b044b7"
        - name: TYK_GW_LISTENPORT
          value: "8080"
        - name: TYK_GW_HTTPSERVEROPTIONS_USESSL
          value: "false"
        - name: TYK_GW_POLICIES_POLICYPATH
          value: "/opt/tyk-gateway/policies"
        volumeMounts:
        - name: tyk-conf
          mountPath: /opt/tyk-gateway/tyk.conf
          subPath: tyk.conf
        - name: policies
          mountPath: /opt/tyk-gateway/policies
      volumes:
      - name: tyk-conf
        configMap:
          name: tyk-conf
      - name: policies
        configMap:
          name: tyk-policies
---
apiVersion: v1
kind: Service
metadata:
  name: tyk-gateway
  namespace: tyk
  labels:
    app: tyk-gateway
spec:
  selector:
    app: tyk-gateway
  ports:
  - port: 8080
    targetPort: 8080
    protocol: TCP
  type: LoadBalancer
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: tyk-conf
  namespace: tyk
data:
  tyk.conf: |
    {
      "listen_port": 8080,
      "secret": "352d20ee67be67f6340b4c0605b044b7",
      "node_secret": "352d20ee67be67f6340b4c0605b044b7",
      "template_path": "/opt/tyk-gateway/templates",
      "tyk_js_path": "/opt/tyk-gateway/js/tyk.js",
      "middleware_path": "/opt/tyk-gateway/middleware",
      "use_db_app_configs": false,
      "app_path": "/opt/tyk-gateway/apps/",
      "storage": {
        "type": "redis",
        "host": "tyk-redis-master.tyk.svc.cluster.local",
        "port": 6379,
        "username": "",
        "password": "",
        "database": 0,
        "optimisation_max_idle": 2000
      },
      "enable_analytics": true,
      "analytics_config": {
        "type": "csv",
        "csv_dir": "/tmp",
        "mongo_url": "",
        "mongo_db_name": "",
        "mongo_collection": "",
        "purge_delay": -1,
        "ignored_ips": []
      },
      "health_check": {
        "enable_health_checks": true,
        "health_check_value_timeouts": 60
      },
      "optimisations_use_async_session_write": true,
      "enable_non_transactional_rate_limiter": true,
      "enable_sentinel_rate_limiter": false,
      "enable_redis_rolling_limiter": false,
      "allow_master_keys": false,
      "policies": {
        "policy_source": "file",
        "policy_record_name": "policies"
      },
      "hash_keys": true,
      "close_connections": false,
      "http_server_options": {
        "enable_websockets": true
      },
      "allow_insecure_configs": true,
      "coprocess_options": {
        "enable_coprocess": false
      },
      "enable_bundle_downloader": true,
      "bundle_base_url": "",
      "global_session_lifetime": 100,
      "force_global_session_lifetime": false,
      "max_idle_connections_per_host": 500
    }
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: tyk-policies
  namespace: tyk
data:
  policies.json: |
    {
      "default": {
        "rate": 1000,
        "per": 60,
        "quota_max": 10000,
        "quota_renewal_rate": 3600,
        "access_rights": {
          "*": {
            "api_name": "*",
            "api_id": "*"
          }
        },
        "org_id": "1",
        "hmac_enabled": false
      }
    }
EOF

# Wait for Tyk Gateway to be ready
echo "Waiting for Tyk Gateway to be ready..."
kubectl wait --for=condition=ready pod -l app=tyk-gateway -n tyk --timeout=300s

# Create API definition for our Spring Boot app
echo "Creating API definition for rate-limiting-demo..."
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: tyk-apps
  namespace: tyk
data:
  rate-limiting-demo.json: |
    {
      "name": "Rate Limiting Demo API",
      "slug": "rate-limiting-demo",
      "api_id": "rate-limiting-demo",
      "org_id": "1",
      "use_keyless": true,
      "auth": {
        "auth_header_name": "Authorization"
      },
      "definition": {
        "location": "header",
        "key": "x-api-version"
      },
      "version_data": {
        "not_versioned": true,
        "versions": {
          "Default": {
            "name": "Default",
            "use_extended_paths": true
          }
        }
      },
      "proxy": {
        "listen_path": "/api/",
        "target_url": "http://rate-limiting-demo-service.rate-limiting-demo.svc.cluster.local:8080/",
        "strip_listen_path": true
      },
      "active": true,
      "internal": false
    }
EOF

# Restart Tyk Gateway to pick up new API definition
kubectl rollout restart deployment/tyk-gateway -n tyk
kubectl rollout status deployment/tyk-gateway -n tyk

echo ""
echo "Tyk Open Source Gateway setup complete!"
echo ""
echo "Services:"
echo "- Tyk Gateway: http://localhost:8080"
echo "- Your Spring Boot API via Tyk: http://localhost:8080/api/"
echo ""
echo "To access locally, run:"
echo "kubectl port-forward -n tyk service/tyk-gateway 8080:8080"
echo ""
echo "Test the setup:"
echo "curl http://localhost:8080/api/demo"
echo ""
echo "Check services:"
echo "kubectl get pods -n tyk"
echo "kubectl get services -n tyk"