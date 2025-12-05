#!/bin/bash
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}  Cleaning up OTEL Demo resources      ${NC}"
echo -e "${YELLOW}========================================${NC}"

# Delete demo application resources
echo -e "\n${GREEN}Deleting demo application...${NC}"
kubectl delete -f k8s/load-generator.yaml --ignore-not-found
kubectl delete -f k8s/app-deployment.yaml --ignore-not-found
kubectl delete -f k8s/namespace.yaml --ignore-not-found

# Delete DDOT Gateway
echo -e "\n${GREEN}Deleting DDOT Gateway...${NC}"
helm uninstall datadog -n datadog --ignore-not-found || true
kubectl delete namespace datadog --ignore-not-found

echo -e "\n${GREEN}Cleanup complete!${NC}"

