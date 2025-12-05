#!/bin/bash
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}  OTEL Demo with DDOT Gateway Setup    ${NC}"
echo -e "${GREEN}========================================${NC}"

# Check required environment variables
if [ -z "$DD_API_KEY" ]; then
    echo -e "${RED}Error: DD_API_KEY environment variable is not set${NC}"
    echo "Please export your Datadog API key:"
    echo "  export DD_API_KEY=your-api-key"
    exit 1
fi

if [ -z "$DD_APP_KEY" ]; then
    echo -e "${YELLOW}Warning: DD_APP_KEY is not set. Some features may be limited.${NC}"
fi

# Configuration
PROJECT_ID=${PROJECT_ID:-$(gcloud config get-value project)}
REGION=${REGION:-us-central1}
IMAGE_NAME="otel-demo"
IMAGE_TAG="latest"
GCR_IMAGE="gcr.io/${PROJECT_ID}/${IMAGE_NAME}:${IMAGE_TAG}"
DD_SITE=${DD_SITE:-datadoghq.com}

echo -e "\n${YELLOW}Configuration:${NC}"
echo "  Project ID: $PROJECT_ID"
echo "  Region: $REGION"
echo "  Image: $GCR_IMAGE"
echo "  DD Site: $DD_SITE"

# Step 1: Build and push Docker image
echo -e "\n${GREEN}Step 1: Building and pushing Docker image...${NC}"
cd app
docker build --platform linux/amd64 -t $IMAGE_NAME:$IMAGE_TAG .
docker tag $IMAGE_NAME:$IMAGE_TAG $GCR_IMAGE
docker push $GCR_IMAGE
cd ..

# Step 2: Update Kubernetes manifest with the correct image
echo -e "\n${GREEN}Step 2: Updating Kubernetes manifests...${NC}"
sed -i.bak "s|image: otel-demo:latest|image: ${GCR_IMAGE}|g" k8s/app-deployment.yaml
rm -f k8s/app-deployment.yaml.bak

# Step 3: Add Datadog Helm repo
echo -e "\n${GREEN}Step 3: Setting up Datadog Helm repo...${NC}"
helm repo add datadog https://helm.datadoghq.com
helm repo update

# Step 4: Create namespaces
echo -e "\n${GREEN}Step 4: Creating namespaces...${NC}"
kubectl apply -f k8s/namespace.yaml
kubectl create namespace datadog --dry-run=client -o yaml | kubectl apply -f -

# Step 5: Deploy DDOT Gateway
echo -e "\n${GREEN}Step 5: Deploying DDOT Gateway...${NC}"
helm upgrade --install datadog datadog/datadog \
    --namespace datadog \
    -f helm/ddot-gateway-values.yaml \
    --set datadog.apiKey=$DD_API_KEY \
    --set datadog.appKey=$DD_APP_KEY \
    --set datadog.site=$DD_SITE

# Wait for gateway to be ready
echo -e "\n${YELLOW}Waiting for DDOT Gateway to be ready...${NC}"
kubectl rollout status deployment/datadog-otel-agent-gateway -n datadog --timeout=120s || true

# Step 6: Deploy the demo application
echo -e "\n${GREEN}Step 6: Deploying demo application...${NC}"
kubectl apply -f k8s/app-deployment.yaml

# Wait for app to be ready
echo -e "\n${YELLOW}Waiting for demo app to be ready...${NC}"
kubectl rollout status deployment/otel-demo-app -n otel-demo --timeout=120s || true

# Step 7: Deploy load generator
echo -e "\n${GREEN}Step 7: Deploying load generator...${NC}"
kubectl apply -f k8s/load-generator.yaml

echo -e "\n${GREEN}========================================${NC}"
echo -e "${GREEN}  Deployment Complete!                  ${NC}"
echo -e "${GREEN}========================================${NC}"

echo -e "\n${YELLOW}Next steps:${NC}"
echo "1. Check DDOT Gateway status:"
echo "   kubectl get pods -n datadog"
echo ""
echo "2. Check demo app status:"
echo "   kubectl get pods -n otel-demo"
echo ""
echo "3. View gateway logs:"
echo "   kubectl logs -n datadog -l app=datadog-otel-agent-gateway -f"
echo ""
echo "4. View app logs:"
echo "   kubectl logs -n otel-demo -l app=otel-demo-app -f"
echo ""
echo "5. Port-forward to test locally:"
echo "   kubectl port-forward -n otel-demo svc/otel-demo-app 8080:80"
echo "   curl http://localhost:8080/api/hello"
echo ""
echo "6. View traces in Datadog:"
echo "   https://app.${DD_SITE}/apm/traces?query=service:otel-demo"
echo ""

