#!/bin/bash

set -e

echo "=== Rate Limiting Demo: Testing All Three Approaches ==="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_header() {
    echo -e "\n${BLUE}=== $1 ===${NC}\n"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

# Check prerequisites
print_header "Checking Prerequisites"

command -v kubectl >/dev/null 2>&1 || { print_error "kubectl is required but not installed."; exit 1; }
command -v curl >/dev/null 2>&1 || { print_error "curl is required but not installed."; exit 1; }
command -v oha >/dev/null 2>&1 || print_warning "oha not found. Install with: cargo install oha or brew install oha"

print_success "Prerequisites check completed"

# Test 1: Application-Level Rate Limiting
print_header "Test 1: Application-Level Rate Limiting (Spring Boot + Bucket4j)"

echo "Testing basic plan (10 requests/minute) with individual requests..."
for i in {1..12}; do
    echo -n "Request $i: "
    response=$(curl -s -w "%{http_code}" -H "X-API-Key: user-basic-123" -H "X-Plan-Type: basic" \
        http://api-basic.local/api/hello -o /dev/null)
    
    if [ "$response" = "200" ]; then
        echo -e "${GREEN}✅ Success${NC}"
    elif [ "$response" = "429" ]; then
        echo -e "${YELLOW}⚠️  Rate Limited${NC}"
    else
        echo -e "${RED}❌ Error ($response)${NC}"
    fi
    sleep 6
done

if command -v oha >/dev/null 2>&1; then
    echo -e "\nTesting with oha burst (should trigger rate limiting):"
    oha -n 15 -c 1 --no-tui \
      -H "X-API-Key: user-basic-oha" \
      -H "X-Plan-Type: basic" \
      http://api-basic.local/api/hello 2>/dev/null | grep -E "(Total:|Success rate:|Status)"
fi

echo -e "\nTesting premium plan (100 requests/minute)..."
success_count=0
for i in {1..15}; do
    response=$(curl -s -w "%{http_code}" -H "X-API-Key: user-premium-456" -H "X-Plan-Type: premium" \
        http://api-basic.local/api/hello -o /dev/null)
    
    if [ "$response" = "200" ]; then
        ((success_count++))
    fi
done
print_success "Premium plan: $success_count/15 requests succeeded"

# Test 2: Infrastructure-Level Rate Limiting  
print_header "Test 2: Infrastructure-Level Rate Limiting (Kubernetes Ingress)"

echo "Testing basic ingress rate limiting (10 requests/minute per IP)..."
success_count=0
rate_limited_count=0

for i in {1..15}; do
    response=$(curl -s -w "%{http_code}" http://api-basic.local/api/hello -o /dev/null)
    
    if [ "$response" = "200" ]; then
        ((success_count++))
    elif [ "$response" = "429" ] || [ "$response" = "503" ]; then
        ((rate_limited_count++))
    fi
    sleep 4
done

print_success "Ingress basic: $success_count/15 requests succeeded, $rate_limited_count rate limited"

echo -e "\nTesting advanced ingress rate limiting..."
echo "Testing /api/heavy endpoint (5 requests/minute)..."
heavy_success=0
for i in {1..8}; do
    response=$(curl -s -w "%{http_code}" -H "X-API-Key: heavy-user-123" \
        http://api-advanced.local/api/heavy -o /dev/null)
    
    if [ "$response" = "200" ]; then
        ((heavy_success++))
    fi
    sleep 12
done
print_success "Heavy endpoint: $heavy_success/8 requests succeeded"

# Test 3: API Gateway Rate Limiting
print_header "Test 3: API Gateway Rate Limiting (Tyk)"

# Check if Tyk is running
if ! kubectl get pods -n tyk >/dev/null 2>&1; then
    print_warning "Tyk namespace not found. Make sure Tyk is deployed."
else
    # Set up port forwarding for Tyk
    kubectl port-forward -n tyk service/gateway-svc-tyk 8080:8080 >/dev/null 2>&1 &
    TYK_PF_PID=$!
    sleep 5
    
    echo "Testing Tyk rate limiting..."
    
    # Test with a simple key (assuming it exists or using keyless)
    success_count=0
    for i in {1..12}; do
        response=$(curl -s -w "%{http_code}" -H "X-API-Key: test-key-123" \
            http://localhost:8080/spring-api/api/hello -o /dev/null 2>/dev/null)
        
        if [ "$response" = "200" ]; then
            ((success_count++))
        fi
        sleep 5
    done
    
    print_success "Tyk Gateway: $success_count/12 requests succeeded"
    
    # Clean up port forwarding
    kill $TYK_PF_PID >/dev/null 2>&1 || true
fi

# Performance Comparison
print_header "Performance Comparison"

if command -v oha >/dev/null 2>&1; then
    echo "Running performance tests with oha..."
    
    # Test 1: Application-level
    echo "Testing Application-level performance..."
    oha -n 50 -c 5 \
      -H "X-API-Key: perf-test" \
      -H "X-Plan-Type: premium" \
      http://api-basic.local/api/hello > app_perf.txt 2>&1
    app_rps=$(grep "Requests/sec" app_perf.txt | awk '{print $2}' | head -1)
    print_success "Application-level: $app_rps requests/sec"
    
    # Test 2: Infrastructure-level  
    echo "Testing Infrastructure-level performance..."
    oha -n 50 -c 5 \
      http://api-basic.local/api/hello > ingress_perf.txt 2>&1
    ingress_rps=$(grep "Requests/sec" ingress_perf.txt | awk '{print $2}' | head -1)
    print_success "Infrastructure-level: $ingress_rps requests/sec"
    
    echo -e "\nPerformance summary:"
    echo "- Application-level (Bucket4j): $app_rps req/sec"  
    echo "- Infrastructure-level (Ingress): $ingress_rps req/sec"
    
else
    print_warning "oha not available. Skipping performance tests."
fi

# Summary
print_header "Demo Summary"

echo "✅ Application-level rate limiting: Flexible, fine-grained control"
echo "✅ Infrastructure-level rate limiting: High performance, simple setup"  
echo "✅ API Gateway rate limiting: Centralized management, advanced features"

echo -e "\n${BLUE}Demo completed successfully!${NC}"
echo -e "\nFor detailed analysis, check the generated performance files:"
echo "- app_perf.txt"
echo "- ingress_perf.txt"

# Cleanup
rm -f app_perf.txt ingress_perf.txt 2>/dev/null || true