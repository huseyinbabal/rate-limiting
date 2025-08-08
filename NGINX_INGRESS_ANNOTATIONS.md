# NGINX Ingress Controller Rate Limiting Annotations (2025)

This document provides a comprehensive guide to the latest NGINX Ingress Controller rate limiting annotations.

## Core Rate Limiting Annotations

### Request-Based Rate Limiting

| Annotation | Description | Example |
|------------|-------------|---------|
| `nginx.ingress.kubernetes.io/limit-rps` | Number of requests per second from a given IP per controller replica | `"10"` |
| `nginx.ingress.kubernetes.io/limit-rpm` | Number of requests per minute from a given IP per controller replica | `"100"` |

### Connection-Based Rate Limiting

| Annotation | Description | Example |
|------------|-------------|---------|
| `nginx.ingress.kubernetes.io/limit-connections` | Number of concurrent connections from a single IP per controller replica | `"5"` |

### Burst Control

| Annotation | Description | Example |
|------------|-------------|---------|
| `nginx.ingress.kubernetes.io/limit-burst-multiplier` | Multiplier of the limit rate for burst size (default: 5) | `"3"` |

### Whitelisting

| Annotation | Description | Example |
|------------|-------------|---------|
| `nginx.ingress.kubernetes.io/limit-whitelist` | Client IP source ranges excluded from rate limiting | `"10.0.0.0/8,192.168.0.0/16"` |

## Important Considerations

### 1. Per-Replica Limits
Rate limits are applied **per Ingress NGINX controller replica**. If you have multiple replicas:
- 2 replicas with `limit-rpm: "60"` = effective limit of 120 requests/minute
- Use Horizontal Pod Autoscaler (HPA) carefully as it makes limits dynamic

### 2. Priority Order
When multiple annotations are specified, limits are applied in order:
1. `limit-connections`
2. `limit-rpm` 
3. `limit-rps`

### 3. Burst Behavior
- Default burst multiplier is 5x the set limit
- `limit-rpm: "10"` with default burst = allows up to 50 requests in burst
- Use `limit-burst-multiplier` to customize burst behavior

## Complete Examples

### Basic Rate Limiting
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: basic-rate-limit
  annotations:
    nginx.ingress.kubernetes.io/limit-rpm: "60"
    nginx.ingress.kubernetes.io/limit-burst-multiplier: "2"
spec:
  rules:
  - host: api.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: backend-service
            port:
              number: 8080
```

### Advanced Rate Limiting
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: advanced-rate-limit
  annotations:
    # Multiple rate limiting layers
    nginx.ingress.kubernetes.io/limit-connections: "10"
    nginx.ingress.kubernetes.io/limit-rpm: "100"
    nginx.ingress.kubernetes.io/limit-rps: "5"
    
    # Custom burst behavior
    nginx.ingress.kubernetes.io/limit-burst-multiplier: "3"
    
    # Whitelist internal networks
    nginx.ingress.kubernetes.io/limit-whitelist: "10.0.0.0/8,172.16.0.0/12,192.168.0.0/16"
spec:
  rules:
  - host: api.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: backend-service
            port:
              number: 8080
```

### Heavy vs Light Endpoints
```yaml
# Heavy endpoint - strict limits
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: heavy-endpoint
  annotations:
    nginx.ingress.kubernetes.io/limit-rpm: "5"
    nginx.ingress.kubernetes.io/limit-connections: "2"
    nginx.ingress.kubernetes.io/limit-burst-multiplier: "1"
spec:
  rules:
  - host: api.example.com
    http:
      paths:
      - path: /api/heavy
        pathType: Exact
        backend:
          service:
            name: backend-service
            port:
              number: 8080

---
# Light endpoint - generous limits  
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: light-endpoint
  annotations:
    nginx.ingress.kubernetes.io/limit-rpm: "100"
    nginx.ingress.kubernetes.io/limit-connections: "20"
    nginx.ingress.kubernetes.io/limit-burst-multiplier: "5"
spec:
  rules:
  - host: api.example.com
    http:
      paths:
      - path: /api/light
        pathType: Exact
        backend:
          service:
            name: backend-service
            port:
              number: 8080
```

## Testing Rate Limits

### Using curl
```bash
# Test individual requests
for i in {1..15}; do
  echo "Request $i:"
  curl -w "%{http_code}\n" http://api.example.com/
  sleep 4
done
```

### Using oha
```bash
# Burst test to trigger rate limiting
oha -n 20 -c 1 --no-tui http://api.example.com/

# Sustained load test
oha --qps 5 -z 60s http://api.example.com/
```

## Troubleshooting

### Common Issues

1. **Rate limits not working**
   - Check ingress controller logs: `kubectl logs -n ingress-nginx deployment/ingress-nginx-controller`
   - Verify annotations are correctly applied: `kubectl describe ingress <name>`

2. **Higher than expected throughput**
   - Remember limits are per replica
   - Check replica count: `kubectl get pods -n ingress-nginx`

3. **403/503 errors**
   - 503: Connection limit exceeded
   - 429: Rate limit exceeded
   - Check if your IP is whitelisted

### Monitoring
```bash
# Check ingress configuration
kubectl describe ingress <ingress-name>

# Monitor ingress controller logs
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller -f

# Check rate limiting in action
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller | grep "limiting"
```

## Migration from Old Annotations

If you're migrating from older NGINX Ingress versions:

| Old Annotation (Deprecated) | New Annotation (2025) |
|------------------------------|------------------------|
| `nginx.ingress.kubernetes.io/rate-limit-rpm` | `nginx.ingress.kubernetes.io/limit-rpm` |
| `nginx.ingress.kubernetes.io/rate-limit-connections` | `nginx.ingress.kubernetes.io/limit-connections` |
| `nginx.ingress.kubernetes.io/rate-limit-burst` | `nginx.ingress.kubernetes.io/limit-burst-multiplier` |

## Best Practices

1. **Start with conservative limits** and monitor impact
2. **Use connection limits** for DDoS protection
3. **Implement burst control** for traffic spikes
4. **Whitelist trusted sources** (monitoring, health checks)
5. **Monitor ingress controller metrics** for rate limiting effectiveness
6. **Consider multiple ingress resources** for different endpoints
7. **Account for replica scaling** in HPA environments

## References

- [NGINX Ingress Controller Annotations](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/)
- [Rate Limiting Configuration](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/configmap/)
- [NGINX Rate Limiting Module](http://nginx.org/en/docs/http/ngx_http_limit_req_module.html)