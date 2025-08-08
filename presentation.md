---
marp: true
theme: default
paginate: true
backgroundColor: #fff
backgroundImage: url('https://marp.app/assets/hero-background.svg')
style: |
  section {
    font-size: 22px;
  }
  h1 {
    font-size: 36px;
  }
  h2 {
    font-size: 28px;
  }
  h3 {
    font-size: 24px;
  }
  code {
    font-size: 18px;
  }
  pre {
    font-size: 16px;
  }
  table {
    font-size: 18px;
  }
---

# Rate Limiting: Protecting Your APIs

## A Comprehensive Guide to Implementation Strategies

### Huseyin Babal

### Date: August 2, 2025

---

# Agenda

- What is Rate Limiting?
- Why Rate Limiting Matters
- Rate Limiting Algorithms
- Implementation Approaches
- Bucket4j Framework
- Spring Boot Integration
- Kubernetes Ingress Controller
- API Gateway Solutions
- Comparison of Approaches
- Demo Time

---

# What is Rate Limiting?

Rate limiting is a technique used to control the amount of incoming requests to an API or service within a specific time window.

## Key Concepts:

- **Throttling**: Slowing down requests
- **Request quotas**: Maximum allowed requests
- **Time windows**: Period for counting requests
- **Rate limiting policies**: Rules defining limits

---

# Why Rate Limiting Matters

## Protection Against:

- **DoS/DDoS attacks**
- **API abuse**
- **Resource exhaustion**
- **Cost overruns**

## Benefits:

- **Service availability**
- **Fair resource usage**
- **Performance optimization**
- **Revenue protection**

---

# Rate Limiting Algorithms

## 1. Token Bucket

## 2. Leaky Bucket

## 3. Fixed Window Counter

## 4. Sliding Window Log

## 5. Sliding Window Counter

---

# Token Bucket Algorithm

```
┌─────────────┐    tokens    ┌─────────────┐
│   Bucket    │ ◄────────── │   Source    │
│             │              │             │
│ ●●●●●●●●●   │              └─────────────┘
│             │
└─────────────┘
      ▲
      │ consume token
      │ per request
┌─────────────┐
│   Request   │
└─────────────┘
```

## Characteristics:

- Allows **burst traffic**
- **Smooth rate limiting**
- **Self-replenishing**

---

# Leaky Bucket Algorithm

```
┌─────────────┐
│   Requests  │ ──► Queue
│             │
└─────────────┘
      │
      ▼
┌─────────────┐
│   Bucket    │
│             │ ──► Fixed rate output
│   ●●●●●●    │
│             │
└─────────────┘
```

## Characteristics:

- **Constant output rate**
- **Queue overflow protection**
- **Traffic shaping**

---

# Fixed Window Counter

```
Window 1      Window 2      Window 3
00:00-00:59   01:00-01:59   02:00-02:59
┌───────────┐ ┌───────────┐ ┌───────────┐
│ Count: 95 │ │ Count: 103│ │ Count: 67 │
│ Limit: 100│ │ Limit: 100│ │ Limit: 100│
└───────────┘ └───────────┘ └───────────┘
     ✓             ✗             ✓
```

## Characteristics:

- **Simple implementation**
- **Memory efficient**
- **Burst at window boundaries**

---

# Sliding Window Log

```
Current Time: 14:32:15
Window: Last 60 seconds

Requests Log:
14:31:20 ●
14:31:45 ●
14:32:05 ●
14:32:10 ●
14:32:12 ●

Count: 5 requests
Limit: 10 requests ✓
```

## Characteristics:

- **Precise tracking**
- **No boundary issues**
- **Memory intensive**

---

# Sliding Window Counter

```
Previous Window    Current Window
    (weight: 0.5)    (weight: 0.5)
┌─────────────────┐ ┌─────────────────┐
│ Count: 80       │ │ Count: 30       │
└─────────────────┘ └─────────────────┘

Estimated current rate: (80 × 0.5) + (30 × 0.5) = 55
Limit: 100 ✓
```

## Characteristics:

- **Good approximation**
- **Memory efficient**
- **Smooth rate limiting**

---

# Algorithm Comparison

| Algorithm              | Accuracy | Memory | Burst Handling | Implementation |
| ---------------------- | -------- | ------ | -------------- | -------------- |
| Token Bucket           | High     | Low    | Excellent      | Medium         |
| Leaky Bucket           | High     | Medium | Good           | Medium         |
| Fixed Window           | Low      | Low    | Poor           | Easy           |
| Sliding Window Log     | Perfect  | High   | Excellent      | Hard           |
| Sliding Window Counter | Good     | Low    | Good           | Medium         |

---

# Introduction to Bucket4j

Bucket4j is a Java rate-limiting library based on token-bucket algorithm.

## Key Features:

- **Thread-safe**
- **Multiple storage backends** (In-memory, Redis, Hazelcast)
- **Flexible configuration**
- **Spring Boot integration**
- **Distributed rate limiting**

---

# Bucket4j Core Concepts

```java
// Create a bucket with 10 tokens capacity
// Refill 1 token per second
Bucket bucket = Bucket4j.builder()
    .addLimit(Bandwidth.classic(10, Refill.intervally(1, Duration.ofSeconds(1))))
    .build();

// Try to consume 1 token
if (bucket.tryConsume(1)) {
    // Request allowed
    processRequest();
} else {
    // Request denied
    return ResponseEntity.status(429).build();
}
```

---

# Spring Boot Integration Approaches

## 1. **Application-Level Rate Limiting**

- Bucket4j with Spring Boot
- Custom filters/interceptors
- In-memory or distributed storage

## 2. **Infrastructure-Level Rate Limiting**

- Kubernetes Ingress Controller
- Load balancer configuration

## 3. **API Gateway Rate Limiting**

- Tyk, Kong, AWS API Gateway
- Centralized policy management

---

# Spring Boot + Bucket4j Implementation

## Recommended Approach - Spring Boot Starter:

```xml
<dependency>
    <groupId>com.giffing.bucket4j.spring.boot.starter</groupId>
    <artifactId>bucket4j-spring-boot-starter</artifactId>
    <version>0.12.7</version>
</dependency>
```

## Alternative - Core Dependencies:

```xml
<dependency>
    <groupId>com.github.vladimir-bukhtoyarov</groupId>
    <artifactId>bucket4j-core</artifactId>
    <version>7.6.0</version>
</dependency>
```

---

# Configuration-Based Rate Limiting (Recommended)

```yaml
bucket4j:
  enabled: true
  filters:
    - cache-name: rate-limit-buckets
      url: .*
      rate-limits:
        - cache-key: "getHeader('X-API-Key')"
          condition: "getHeader('X-API-Key') != null"
          bandwidths:
            - capacity: 100
              time: 1
              unit: minutes
          execute-condition: "getHeader('X-Plan-Type') == 'premium'"
  cache-to-use: redis
```

**Benefits**: Zero boilerplate code, configuration-driven, built-in metrics

---

# Bucket Service Implementation

```java
@Service
public class BucketService {

    private final Map<String, Bucket> buckets = new ConcurrentHashMap<>();

    public Bucket getBucket(String clientId) {
        return buckets.computeIfAbsent(clientId, this::createBucket);
    }

    private Bucket createBucket(String clientId) {
        return Bucket4j.builder()
            .addLimit(Bandwidth.classic(100,
                Refill.intervally(100, Duration.ofMinutes(1))))
            .build();
    }
}
```

---

# Kubernetes Ingress Controller Rate Limiting

## NGINX Ingress Controller Annotations (2025):

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: rate-limited-ingress
  annotations:
    nginx.ingress.kubernetes.io/limit-rpm: "60"
    nginx.ingress.kubernetes.io/limit-connections: "10"
    nginx.ingress.kubernetes.io/limit-burst-multiplier: "3"
    nginx.ingress.kubernetes.io/limit-whitelist: "10.0.0.0/24"
spec:
  rules:
    - host: api.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: spring-app
                port:
                  number: 8080
```

---

# Advanced Ingress Rate Limiting (2025)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  annotations:
    # Request rate limiting
    nginx.ingress.kubernetes.io/limit-rpm: "100"
    nginx.ingress.kubernetes.io/limit-rps: "5"

    # Connection limiting
    nginx.ingress.kubernetes.io/limit-connections: "20"

    # Burst control
    nginx.ingress.kubernetes.io/limit-burst-multiplier: "5"

    # Whitelist trusted IPs
    nginx.ingress.kubernetes.io/limit-whitelist: "10.0.0.0/8,192.168.0.0/16"
```

---

# API Gateway: Tyk Overview

Tyk is an open-source API Gateway with built-in rate limiting capabilities.

## Key Features:

- **Multiple rate limiting algorithms**
- **Per-key rate limiting**
- **GraphQL support**
- **Analytics and monitoring**
- **GitOps workflow**

---

# Tyk Rate Limiting Configuration

```json
{
  "name": "Rate Limited API",
  "api_id": "rate-limited-api",
  "org_id": "default",
  "definition": {
    "location": "header",
    "key": "X-API-Key"
  },
  "version_data": {
    "default_version": "v1",
    "versions": {
      "v1": {
        "name": "v1",
        "global_rate_limit": {
          "rate": 100,
          "per": 60
        }
      }
    }
  }
}
```

---

# Tyk GitOps with Helm

```yaml
# values.yaml
tyk-gateway:
  gateway:
    rpc:
      rpcSecret: "your-rpc-secret"
    secret: "your-gateway-secret"

tyk-dashboard:
  dashboard:
    adminSecret: "your-admin-secret"

# GitOps sync configuration
sync:
  enabled: true
  repos:
    - url: "https://github.com/your-org/tyk-config.git"
      branch: "main"
      path: "apis/"
```

---

# Comparison: Application vs Infrastructure vs Gateway

| Aspect          | Application (Bucket4j) | Infrastructure (K8s) | Gateway (Tyk) |
| --------------- | ---------------------- | -------------------- | ------------- |
| **Granularity** | High                   | Medium               | High          |
| **Performance** | Good                   | Excellent            | Good          |
| **Flexibility** | High                   | Low                  | High          |
| **Maintenance** | High                   | Low                  | Medium        |
| **Scalability** | Medium                 | High                 | High          |
| **Cost**        | Low                    | Low                  | Medium        |

---

# When to Use Each Approach

## **Application-Level (Bucket4j)**

- Complex business logic
- Fine-grained control
- Custom rate limiting rules

## **Infrastructure-Level (K8s Ingress)**

- Simple rate limiting
- High performance requirements
- Uniform policies

## **API Gateway (Tyk)**

- Multiple services
- Centralized management
- Advanced features needed

---

# Performance Considerations

## **Latency Impact:**

- Application: ~1-2ms overhead
- Infrastructure: ~0.1-0.5ms overhead
- Gateway: ~2-5ms overhead

## **Throughput:**

- Application: Depends on algorithm
- Infrastructure: Minimal impact
- Gateway: Gateway-dependent

## **Memory Usage:**

- Application: Algorithm-dependent
- Infrastructure: Minimal
- Gateway: Moderate

---

# Monitoring and Observability

## **Metrics to Track:**

- Request rate
- Rate limit hits
- Error rates
- Response times

## **Tools:**

- Prometheus + Grafana
- Application metrics
- Infrastructure monitoring
- Gateway analytics

---

# Best Practices

## **Design Principles:**

- **Start simple, evolve complexity**
- **Consider client experience**
- **Plan for scale**
- **Monitor and alert**

## **Implementation:**

- **Use appropriate algorithms**
- **Handle edge cases**
- **Provide clear error messages**
- **Consider graceful degradation**

---

# Common Pitfalls

## **Technical Issues:**

- **Race conditions** in distributed systems
- **Clock synchronization** problems
- **Memory leaks** in long-running applications

## **Business Issues:**

- **Over-restrictive limits**
- **Poor user experience**
- **Inadequate monitoring**

---

# Security Considerations

## **Attack Vectors:**

- **Distributed attacks**
- **Rate limit bypass**
- **Resource exhaustion**

## **Mitigation:**

- **Multiple layers of protection**
- **Proper client identification**
- **Anomaly detection**

---

# Demo Architecture

```
┌─────────────┐    ┌─────────────────┐    ┌─────────────┐
│   Client    │───▶│  Tyk Gateway    │───▶│ Spring App  │
└─────────────┘    │  (Rate Limit)   │    │ (Rate Limit)│
                   └─────────────────┘    └─────────────┘
                            │                      │
                            ▼                      ▼
                   ┌─────────────────┐    ┌─────────────┐
                   │ K8s Ingress     │    │   Redis     │
                   │ (Rate Limit)    │    │  (Storage)  │
                   └─────────────────┘    └─────────────┘
```

---

# Demo Time!

## What We'll Demonstrate:

1. **Spring Boot Application** with Bucket4j rate limiting
2. **Kubernetes Ingress Controller** rate limiting
3. **Tyk API Gateway** with GitOps configuration
4. **Performance comparison** between approaches
5. **Monitoring and metrics** collection

Let's see rate limiting in action! 🚀

---

# Thank You!

## Questions & Discussion

### Resources:

- **Bucket4j**: https://github.com/bucket4j/bucket4j
- **Tyk**: https://tyk.io/
- **Demo Repository**: Available in README.md

### Contact:

- **GitHub**: https://github.com/huseyinbabal
