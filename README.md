# Rate Limiting Demo: Three Implementation Approaches

This repository demonstrates three different approaches to implementing rate limiting:

1. **Application-Level**: Spring Boot with Bucket4j + Redis-Redisson
2. **Infrastructure-Level**: Kubernetes Ingress Controller (NGINX) 
3. **API Gateway-Level**: Tyk Open Source Gateway

## 📋 Prerequisites

Before running the demo, ensure you have the following installed:

- **Java 17+**
- **Maven 3.8+**
- **Docker & Docker Desktop**
- **Minikube** (with ingress addon enabled)
- **kubectl**
- **Helm 3+**
- **curl** (for testing)
- **oha** (for load testing) - Install with: `cargo install oha` or `brew install oha`

## 🚀 Quick Start

### 1. Clone and Build

```bash
git clone <repository-url>
cd rate-limiting
mvn clean package
docker build -t rate-limiting-demo:v1.1.1 .
```

### 2. Start Minikube

```bash
# Start minikube
minikube start --driver=docker --cpus=4 --memory=8192

# Enable ingress addon
minikube addons enable ingress

# Load Docker image into minikube
minikube image load rate-limiting-demo:v1.1.1
```

### 3. Create Namespace and Deploy Application

```bash
# Create namespace
kubectl create namespace rate-limiting-demo

# Apply all Kubernetes manifests
kubectl apply -f k8s/

# Wait for deployments to be ready
kubectl wait --for=condition=available deployment/rate-limiting-demo -n rate-limiting-demo --timeout=300s
kubectl wait --for=condition=available deployment/redis -n rate-limiting-demo --timeout=300s
```

### 4. Start Minikube Tunnel (Required for Ingress)

```bash
# Start minikube tunnel (run in a separate terminal - keep it running)
minikube tunnel
```

**Important**: Keep the `minikube tunnel` command running in a separate terminal throughout the demo.

### 5. Set up Ingress Host Resolution

```bash
# Add entries to /etc/hosts (using 127.0.0.1 since we're using minikube tunnel)
echo "127.0.0.1 api-premium.local" | sudo tee -a /etc/hosts
echo "127.0.0.1 api-basic.local" | sudo tee -a /etc/hosts
echo "127.0.0.1 api-anonymous.local" | sudo tee -a /etc/hosts
echo "127.0.0.1 api-advanced.local" | sudo tee -a /etc/hosts
```

**Alternative**: If you don't want to modify /etc/hosts, use the Host header:
```bash
curl -H "Host: api-basic.local" http://127.0.0.1/demo
```

### 6. Deploy Tyk Open Source Gateway

```bash
cd tyk
./setup-tyk.sh
```

## 🧪 Demo Scenarios

### Scenario 1: Application-Level Rate Limiting (Spring Boot + Bucket4j)

This demonstrates rate limiting implemented directly in the Spring Boot application using Bucket4j with Redis-Redisson backend.

#### Test Basic Plan (10 requests/minute)

```bash
# Test with basic plan - individual requests to see rate limiting
for i in {1..15}; do
  echo "Request $i:"
  curl -H "X-API-Key: user-basic-123" \
       -H "X-Plan-Type: basic" \
       http://api-basic.local/demo
  echo -e "\n---"
  sleep 1
done

# Alternative: Use oha for burst testing
oha -n 15 -c 1 --no-tui \
  -H "X-API-Key: user-basic-123" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/demo
```

**Expected Result**: First 10 requests succeed (HTTP 200), then rate limiting kicks in (HTTP 429).

#### Test Premium Plan (100 requests/minute)

```bash
# Test with premium plan - individual requests
for i in {1..15}; do
  echo "Request $i:"
  curl -H "X-API-Key: user-premium-456" \
       -H "X-Plan-Type: premium" \
       http://api-premium.local/demo
  echo -e "\n---"
done

# Alternative: Use oha for rapid testing
oha -n 50 -c 5 --no-tui \
  -H "X-API-Key: user-premium-456" \
  -H "X-Plan-Type: premium" \
  http://api-premium.local/demo
```

#### Test Anonymous Users (5 requests/minute)

```bash
# Test without API key - anonymous users
for i in {1..8}; do
  echo "Request $i (Anonymous):"
  curl http://api-anonymous.local/demo
  echo -e "\n---"
  sleep 1
done

# Burst test for anonymous users
oha -n 10 -c 1 --no-tui http://api-anonymous.local/demo
```

#### Load Test with oha

```bash
# Test basic plan under load
oha -n 50 -c 5 \
  -H "X-API-Key: user-basic-123" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/demo

# Test premium plan under load  
oha -n 200 -c 10 \
  -H "X-API-Key: user-premium-456" \
  -H "X-Plan-Type: premium" \
  http://api-premium.local/demo

# Test anonymous users under load
oha -n 30 -c 3 http://api-anonymous.local/demo
```

#### Monitor Application Metrics

```bash
# Check application metrics
kubectl port-forward -n rate-limiting-demo service/rate-limiting-demo-service 8080:8080 &
curl http://localhost:8080/actuator/metrics/bucket4j.buckets

# View Prometheus metrics
curl http://localhost:8080/actuator/prometheus | grep bucket4j

# Check Redis keys (bucket storage)
kubectl port-forward -n rate-limiting-demo service/redis 6379:6379 &
redis-cli -h localhost -p 6379 keys "*bucket*"
```

### Scenario 2: Infrastructure-Level Rate Limiting (Kubernetes Ingress)

This demonstrates rate limiting at the infrastructure level using NGINX Ingress Controller with different rate limits per tier.

#### Test Basic Ingress Rate Limiting (10 requests/minute per IP)

```bash
# Test basic rate limiting - individual requests with delays
for i in {1..15}; do
  echo "Request $i:"
  curl http://api-basic.local/demo
  echo -e "\n---"
  sleep 2
done

# Alternative: Use oha to trigger rate limiting quickly
oha -n 20 -c 1 --no-tui \
  http://api-basic.local/demo
```

**Expected Result**: After 10 requests, NGINX returns HTTP 503 (Service Temporarily Unavailable).

#### Test Different Ingress Tiers

```bash
# Test Premium tier (100 requests/minute)
echo "Testing Premium tier (100 req/min):"
for i in {1..15}; do
  echo "Request $i:"
  curl http://api-premium.local/demo
  echo -e "\n---"
done

# Test Anonymous tier (5 requests/minute)
echo "Testing Anonymous tier (5 req/min):"
for i in {1..8}; do
  echo "Request $i:"
  curl http://api-anonymous.local/demo
  echo -e "\n---"
  sleep 5
done

# Test Advanced tier (200 requests/minute)
echo "Testing Advanced tier (200 req/min):"
oha -n 50 -c 5 --no-tui http://api-advanced.local/demo
```

#### Compare Ingress vs Application Rate Limiting

```bash
# Test same endpoint through different ingresses (bypasses application rate limiting)
echo "=== Comparison Test ==="

# Direct application rate limiting (10 req/min for basic plan)
echo "Application-level (Bucket4j): Basic plan 10 req/min"
oha -n 15 -c 1 --no-tui \
  -H "X-API-Key: compare-basic" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/demo

# Ingress rate limiting (10 req/min per IP)
echo "Ingress-level (NGINX): 10 req/min per IP"
oha -n 15 -c 1 --no-tui http://api-basic.local/demo
```

#### Load Test Different Ingress Tiers

```bash
# Test all ingress tiers under load
echo "Load testing Premium ingress (100 req/min):"
oha -n 120 -c 5 http://api-premium.local/demo

echo "Load testing Basic ingress (10 req/min):"
oha -n 20 -c 2 http://api-basic.local/demo

echo "Load testing Anonymous ingress (5 req/min):"
oha -n 10 -c 1 http://api-anonymous.local/demo

echo "Load testing Advanced ingress (200 req/min):"
oha -n 250 -c 10 http://api-advanced.local/demo
```

#### Monitor Ingress Metrics

```bash
# Check ingress controller logs for rate limiting
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller | grep "limiting requests"

# Monitor rate limiting in real-time
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller -f | grep -E "(limiting|503)"

# Check ingress status
kubectl describe ingress -n rate-limiting-demo
```

### Scenario 3: API Gateway Rate Limiting (Tyk Open Source)

This demonstrates centralized rate limiting using Tyk Open Source Gateway (no dashboard required).

#### Test Tyk Gateway Rate Limiting

```bash
# Port forward to access Tyk Gateway
kubectl port-forward -n tyk service/tyk-gateway 8080:8080 &

# Test keyless access (default policy: 1000 req/min)
echo "Testing Tyk Gateway (keyless access):"
for i in {1..10}; do
  echo "Request $i:"
  curl http://localhost:8080/api/demo
  echo -e "\n---"
done

# Burst test to see Tyk rate limiting in action
oha -n 50 -c 5 --no-tui http://localhost:8080/api/demo
```

**Expected Result**: Tyk routes traffic to Spring Boot app, applying its own rate limiting (1000 req/min default).

#### Compare All Three Approaches

```bash
echo "=== Three-Layer Rate Limiting Comparison ==="

# Layer 1: Direct to application (Bucket4j)
echo "1. Application-only (bypass Ingress and Tyk):"
kubectl port-forward -n rate-limiting-demo service/rate-limiting-demo-service 8081:8080 &
oha -n 15 -c 1 --no-tui \
  -H "X-API-Key: direct-test" \
  -H "X-Plan-Type: basic" \
  http://localhost:8081/demo

# Layer 2: Through Ingress (NGINX rate limiting + Application)
echo "2. Ingress + Application (NGINX + Bucket4j):"
oha -n 15 -c 1 --no-tui \
  -H "X-API-Key: ingress-test" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/demo

# Layer 3: Through Tyk Gateway (Tyk + Application)
echo "3. Tyk + Application (Tyk + Bucket4j):"
oha -n 15 -c 1 --no-tui \
  -H "X-API-Key: tyk-test" \
  -H "X-Plan-Type: basic" \
  http://localhost:8080/api/demo
```

#### Load Test Tyk Gateway

```bash
# Test Tyk default rate limiting (1000 req/min)
echo "Load testing Tyk Gateway:"
oha -n 200 -c 10 http://localhost:8080/api/demo

# Test combined Tyk + Application rate limiting
echo "Combined rate limiting test (Tyk + Bucket4j):"
oha -n 50 -c 5 \
  -H "X-API-Key: combined-test" \
  -H "X-Plan-Type: basic" \
  http://localhost:8080/api/demo
```

#### Monitor Tyk Gateway

```bash
# Check Tyk Gateway logs
kubectl logs -n tyk deployment/tyk-gateway -f

# Check Tyk Gateway status
kubectl get pods -n tyk
kubectl describe deployment/tyk-gateway -n tyk

# Check Redis storage used by Tyk
kubectl port-forward -n tyk service/tyk-redis-master 6380:6379 &
redis-cli -h localhost -p 6380 info keyspace
```

## 📊 Comprehensive Rate Limiting Analysis

### Three-Layer Performance Comparison

```bash
#!/bin/bash
echo "=== Comprehensive Rate Limiting Performance Comparison ==="

# Create curl timing format file
cat > curl-format.txt << 'EOF'
     time_namelookup:  %{time_namelookup}\n
        time_connect:  %{time_connect}\n
     time_appconnect:  %{time_appconnect}\n
    time_pretransfer:  %{time_pretransfer}\n
       time_redirect:  %{time_redirect}\n
  time_starttransfer:  %{time_starttransfer}\n
                     ----------\n
          time_total:  %{time_total}\n
EOF

# Setup port forwards
kubectl port-forward -n rate-limiting-demo service/rate-limiting-demo-service 8081:8080 &
kubectl port-forward -n tyk service/tyk-gateway 8082:8080 &
sleep 5

echo "1. Direct Application (Bucket4j only):"
time oha -n 50 -c 5 --json \
  -H "X-API-Key: perf-test" \
  -H "X-Plan-Type: basic" \
  http://localhost:8081/demo > app_results.json 2>&1

echo "2. Ingress + Application (NGINX + Bucket4j):"
time oha -n 50 -c 5 --json \
  -H "X-API-Key: perf-test" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/demo > ingress_results.json 2>&1

echo "3. Tyk + Application (Tyk + Bucket4j):"
time oha -n 50 -c 5 --json \
  -H "X-API-Key: perf-test" \
  -H "X-Plan-Type: basic" \
  http://localhost:8082/api/demo > tyk_results.json 2>&1

echo "Performance results saved to *_results.json files"
```

### Latency Analysis

```bash
echo "=== Latency Comparison ==="

# Direct to application
echo "1. Direct to Application (baseline):"
curl -w "@curl-format.txt" -s -o /dev/null \
  -H "X-API-Key: latency-test" \
  -H "X-Plan-Type: basic" \
  http://localhost:8081/demo

# Through NGINX Ingress
echo "2. Through NGINX Ingress:"
curl -w "@curl-format.txt" -s -o /dev/null \
  -H "X-API-Key: latency-test" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/demo

# Through Tyk Gateway
echo "3. Through Tyk Gateway:"
curl -w "@curl-format.txt" -s -o /dev/null \
  -H "X-API-Key: latency-test" \
  -H "X-Plan-Type: basic" \
  http://localhost:8082/api/demo
```

### Rate Limiting Behavior Analysis

```bash
#!/bin/bash
echo "=== Rate Limiting Behavior Analysis ==="

# Function to test rate limiting behavior
test_rate_limiting() {
  local name="$1"
  local url="$2"
  local headers="$3"
  
  echo "Testing $name:"
  
  # Send requests and count HTTP status codes
  local success=0
  local limited=0
  
  for i in {1..20}; do
    if [ -n "$headers" ]; then
      response=$(curl -s -w "%{http_code}" -o /dev/null $headers "$url")
    else
      response=$(curl -s -w "%{http_code}" -o /dev/null "$url")
    fi
    
    if [ "$response" = "200" ]; then
      ((success++))
    else
      ((limited++))
    fi
  done
  
  echo "  Success: $success, Rate Limited: $limited"
  echo "  Rate Limiting Effectiveness: $((limited * 100 / 20))%"
  echo ""
}

# Test each approach
test_rate_limiting "Direct Application (Basic 10/min)" \
  "http://localhost:8081/demo" \
  "-H 'X-API-Key: behavior-test' -H 'X-Plan-Type: basic'"

test_rate_limiting "NGINX Ingress (Basic 10/min)" \
  "http://api-basic.local/demo" \
  "-H 'X-API-Key: behavior-test' -H 'X-Plan-Type: basic'"

test_rate_limiting "Tyk Gateway (1000/min default)" \
  "http://localhost:8082/api/demo" \
  ""
```

## 🔍 Monitoring and Observability

### Application Metrics (Bucket4j + Redis)

```bash
# Port forward to access application metrics
kubectl port-forward -n rate-limiting-demo service/rate-limiting-demo-service 8080:8080 &

# Spring Boot Actuator endpoints
curl http://localhost:8080/actuator/health
curl http://localhost:8080/actuator/metrics | jq '.names[] | select(contains("bucket4j"))'
curl http://localhost:8080/actuator/prometheus | grep bucket4j

# Bucket4j specific metrics
curl http://localhost:8080/actuator/metrics/bucket4j.buckets | jq '.'

# Redis monitoring (application's rate limiting storage)
kubectl port-forward -n rate-limiting-demo service/redis 6379:6379 &
redis-cli -h localhost -p 6379 monitor
```

### Infrastructure Metrics (NGINX Ingress)

```bash
# Ingress Controller status
kubectl get ingress -n rate-limiting-demo
kubectl describe ingress rate-limiting-demo-ingress-basic -n rate-limiting-demo

# NGINX metrics and logs
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller | grep -E "(rate|limit)"
kubectl top pods -n ingress-nginx

# Real-time rate limiting monitoring
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller -f | grep "limiting requests"
```

### API Gateway Metrics (Tyk)

```bash
# Tyk Gateway status and logs
kubectl get pods -n tyk
kubectl logs -n tyk deployment/tyk-gateway -f | grep -E "(rate|limit|api)"

# Tyk Redis storage monitoring
kubectl port-forward -n tyk service/tyk-redis-master 6380:6379 &
redis-cli -h localhost -p 6380 info stats
redis-cli -h localhost -p 6380 keys "*rate*"

# Resource usage
kubectl top pods -n tyk
```

### Unified Monitoring Script

```bash
#!/bin/bash
echo "=== Unified Rate Limiting Monitoring ==="

# Setup port forwards
kubectl port-forward -n rate-limiting-demo service/rate-limiting-demo-service 8080:8080 &
kubectl port-forward -n rate-limiting-demo service/redis 6379:6379 &
kubectl port-forward -n tyk service/tyk-gateway 8082:8080 &
kubectl port-forward -n tyk service/tyk-redis-master 6380:6379 &
sleep 5

echo "1. Application Layer (Bucket4j + Redis):"
echo "   Bucket4j Metrics:"
curl -s http://localhost:8080/actuator/metrics/bucket4j.buckets | jq -r '.measurements[0].value // "No buckets found"'
echo "   Redis Keys:"
redis-cli -h localhost -p 6379 keys "*bucket*" | wc -l

echo ""
echo "2. Infrastructure Layer (NGINX Ingress):"
echo "   Ingress Status:"
kubectl get ingress -n rate-limiting-demo --no-headers | wc -l
echo "   Recent Rate Limiting Events:"
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller --tail=10 | grep -c "limiting" || echo "0"

echo ""
echo "3. API Gateway Layer (Tyk):"
echo "   Gateway Status:"
kubectl get pods -n tyk -l app=tyk-gateway --no-headers | grep Running | wc -l
echo "   Tyk Redis Keys:"
redis-cli -h localhost -p 6380 dbsize

echo ""
echo "Resource Usage Summary:"
kubectl top pods -n rate-limiting-demo --no-headers
kubectl top pods -n tyk --no-headers
```

## 📈 Performance Benchmarks

### Expected Results

| Approach | Latency Overhead | Throughput Impact | Memory Usage | Complexity | Rate Limit Granularity |
|----------|------------------|-------------------|--------------|------------|------------------------|
| Application (Bucket4j) | ~1-3ms | Low-Medium | Medium | High | Per API key, flexible rules |
| Infrastructure (Ingress) | ~0.1-0.5ms | Minimal | Very Low | Low | Per IP, simple rules |
| API Gateway (Tyk) | ~2-5ms | Medium | Medium-High | Medium | Per key, policy-based |

### Scalability Test

```bash
# Gradual load increase test
for concurrency in 1 5 10 20 50; do
  echo "Testing with $concurrency concurrent users..."
  oha -n 1000 -c $concurrency \
    -H "X-API-Key: load-test-$concurrency" \
    http://api-basic.local/api/hello
  sleep 10
done
```

### Advanced oha Testing Examples

```bash
# Rate-limited testing with specific QPS
oha --qps 20 -z 30s \
  -H "X-API-Key: rate-test" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/api/hello

# JSON output for analysis
oha -n 100 -c 10 --json \
  -H "X-API-Key: json-test" \
  http://api-basic.local/api/hello > results.json

# Test with latency percentiles
oha -n 1000 -c 20 \
  --latency-correction \
  -H "X-API-Key: latency-test" \
  http://api-basic.local/api/hello

# Test different HTTP methods
oha -n 50 -c 5 -m POST \
  -H "Content-Type: application/json" \
  -H "X-API-Key: post-test" \
  -d '{"test": "data"}' \
  http://api-basic.local/api/process

# Test with custom intervals (simulate realistic traffic)
oha --qps 5 -z 60s \
  -H "X-API-Key: realistic-test" \
  http://api-basic.local/api/hello
```

### When to Use curl vs oha

| Scenario | Tool | Why |
|----------|------|-----|
| **Individual request inspection** | curl | See exact response content and headers |
| **Rate limit behavior analysis** | curl with sleep | Observe token consumption over time |
| **Load testing** | oha | Efficient concurrent requests |
| **Performance benchmarking** | oha | Detailed statistics and percentiles |
| **CI/CD integration** | oha --json | Machine-readable output |
| **Realistic traffic simulation** | oha --qps | Controlled request rate |

```bash
# Example: Combine both approaches
echo "=== Detailed Rate Limiting Analysis ==="

# 1. Individual request inspection with curl
echo "Step 1: Check initial state"
curl -s -H "X-API-Key: analysis-user" -H "X-Plan-Type: basic" \
  http://api-basic.local/api/hello | jq '.availableTokens'

# 2. Burst test with oha
echo "Step 2: Burst test to trigger rate limiting"
oha -n 12 -c 1 --no-tui \
  -H "X-API-Key: analysis-user" \
  -H "X-Plan-Type: basic" \
  http://api-basic.local/api/hello

# 3. Check remaining tokens
echo "Step 3: Check remaining tokens"
curl -s -H "X-API-Key: analysis-user" -H "X-Plan-Type: basic" \
  http://api-basic.local/api/hello | jq '.availableTokens'
```

## 🛠️ Troubleshooting

### Common Issues

1. **Minikube ingress not working**:
   ```bash
   minikube addons enable ingress
   minikube tunnel  # Run in separate terminal
   ```

2. **Docker image not found in minikube**:
   ```bash
   minikube image load rate-limiting-demo:latest
   ```

3. **Tyk gateway not responding**:
   ```bash
   kubectl logs -n tyk deployment/gateway-tyk
   kubectl get pods -n tyk
   ```

4. **Rate limiting not working**:
   ```bash
   # Check application logs
   kubectl logs -n rate-limiting-demo deployment/spring-app
   
   # Check ingress controller logs
   kubectl logs -n ingress-nginx deployment/ingress-nginx-controller
   ```

## 🧹 Cleanup

```bash
# Clean up Kubernetes resources
kubectl delete namespace rate-limiting-demo
kubectl delete namespace tyk

# Stop minikube
minikube stop

# Remove host entries
sudo sed -i '/api-premium.local/d' /etc/hosts
sudo sed -i '/api-basic.local/d' /etc/hosts
sudo sed -i '/api-anonymous.local/d' /etc/hosts
sudo sed -i '/api-advanced.local/d' /etc/hosts

# Kill port forwards
pkill -f "kubectl port-forward"
```

## 🎯 Quick Test Summary

After setup, run these quick tests to verify each layer:

```bash
# 1. Test Application Rate Limiting
echo "Testing Application Rate Limiting (Bucket4j):"
for i in {1..12}; do curl -H "X-API-Key: test" -H "X-Plan-Type: basic" http://api-basic.local/demo; done

# 2. Test Ingress Rate Limiting  
echo "Testing Ingress Rate Limiting (NGINX):"
for i in {1..12}; do curl http://api-basic.local/demo; done

# 3. Test Tyk Gateway
echo "Testing Tyk Gateway:"
kubectl port-forward -n tyk service/tyk-gateway 8080:8080 &
for i in {1..5}; do curl http://localhost:8080/api/demo; done
```

Expected results:
- **Application**: HTTP 200 (first 10), then HTTP 429 (rate limited)
- **Ingress**: HTTP 200 (first 10), then HTTP 503 (service unavailable)  
- **Tyk**: HTTP 200 (all requests, default 1000/min limit)

## 📚 Additional Resources

- [Bucket4j Documentation](https://github.com/vladimir-bukhtoyarov/bucket4j)
- [NGINX Ingress Rate Limiting](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/#rate-limiting)
- [Tyk Documentation](https://tyk.io/docs/)
- [Spring Boot Actuator](https://docs.spring.io/spring-boot/docs/current/reference/html/actuator.html)

## 🎯 Demo Presentation

To run the presentation:

```bash
# Install Marp CLI (if not already installed)
npm install -g @marp-team/marp-cli

# Generate presentation
marp presentation.md --pdf
marp presentation.md --html

# Serve presentation
marp presentation.md --server
```

## 📝 Notes for Presenters

1. **Start with theory** - Use the presentation slides to explain concepts
2. **Show the code** - Walk through the Spring Boot implementation  
3. **Demo each approach** - Run the curl commands and show rate limiting in action
4. **Compare performance** - Run the benchmark scripts during the demo
5. **Q&A preparation** - Be ready to discuss trade-offs and use cases

The demo is designed to run in approximately 30-45 minutes, leaving time for questions and discussion about real-world implementation strategies.