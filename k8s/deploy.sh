#!/bin/bash

echo "Deploying Rate Limiting Demo Spring App..."

# Deploy Redis
echo "Deploying Redis..."
kubectl apply -f redis-deployment.yaml

# Wait for Redis to be ready
echo "Waiting for Redis to be ready..."
kubectl wait --for=condition=ready pod -l app=redis --timeout=300s

# Deploy Spring Application
echo "Deploying Spring Application..."
kubectl apply -f spring-app-deployment.yaml

# Deploy Ingress
echo "Deploying Ingress..."
kubectl apply -f ingress.yaml

# Wait for Spring App to be ready
echo "Waiting for Spring App to be ready..."
kubectl wait --for=condition=ready pod -l app=rate-limiting-demo --timeout=300s

echo "Deployment completed!"
echo ""
echo "Services deployed:"
kubectl get pods -l app=rate-limiting-demo
kubectl get pods -l app=redis
echo ""
echo "Access the application:"
echo "- Via port-forward: kubectl port-forward service/rate-limiting-demo-service 8080:8080"
echo "- Via ingress: http://rate-limiting-demo.local (add to /etc/hosts)"