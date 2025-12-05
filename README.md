# OpenTelemetry Demo with DDOT Gateway

This demo showcases how to use the **Datadog Distribution of OpenTelemetry (DDOT) Collector** in **gateway deployment mode** to collect and forward traces from a Java application to Datadog.

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         GKE Cluster                             │
│                                                                 │
│  ┌─────────────────┐      ┌─────────────────┐                  │
│  │  Java App Pod   │      │  Java App Pod   │                  │
│  │  + OTEL Agent   │      │  + OTEL Agent   │                  │
│  └────────┬────────┘      └────────┬────────┘                  │
│           │                        │                            │
│           │    OTLP (gRPC:4317)    │                           │
│           └──────────┬─────────────┘                           │
│                      ▼                                          │
│           ┌─────────────────────┐                              │
│           │   DDOT Gateway      │                              │
│           │   (2+ replicas)     │                              │
│           │                     │                              │
│           │  • Receives OTLP    │                              │
│           │  • Batches data     │                              │
│           │  • Enriches tags    │                              │
│           └──────────┬──────────┘                              │
│                      │                                          │
└──────────────────────┼──────────────────────────────────────────┘
                       │
                       ▼
              ┌────────────────┐
              │    Datadog     │
              │   (APM, etc.)  │
              └────────────────┘
```

## 📋 Prerequisites

- **GKE Cluster**: A running Kubernetes cluster in GKE
- **kubectl**: Configured to access your cluster
- **Helm 3**: For deploying the DDOT Collector
- **Docker**: For building the demo app image
- **gcloud CLI**: Configured with your GCP project
- **Datadog Account**: With API and App keys

## 🚀 Quick Start

### 1. Set Environment Variables

```bash
# Required
export DD_API_KEY="your-datadog-api-key"
export DD_APP_KEY="your-datadog-app-key"  # Optional but recommended

# Optional (defaults shown)
export PROJECT_ID=$(gcloud config get-value project)
export DD_SITE="datadoghq.com"  # or datadoghq.eu, us3.datadoghq.com, etc.
```

### 2. Run the Deployment Script

```bash
chmod +x deploy.sh
./deploy.sh
```

### 3. Verify Deployment

```bash
# Check DDOT Gateway
kubectl get pods -n datadog

# Check demo app
kubectl get pods -n otel-demo

# View gateway logs
kubectl logs -n datadog -l app=datadog-otel-agent-gateway -f
```

### 4. Generate Traffic

The load generator is automatically deployed and will start generating traces.

To manually test:

```bash
# Port forward to the app
kubectl port-forward -n otel-demo svc/otel-demo-app 8080:80

# In another terminal
curl http://localhost:8080/api/hello
curl http://localhost:8080/api/work
curl http://localhost:8080/api/chain?depth=3
curl http://localhost:8080/api/risky
```

### 5. View Traces in Datadog

Navigate to: `https://app.datadoghq.com/apm/traces?query=service:otel-demo`

## 📁 Project Structure

```
otel-ddot-demo/
├── app/                          # Java Spring Boot application
│   ├── src/
│   │   └── main/
│   │       ├── java/com/example/demo/
│   │       │   ├── DemoApplication.java
│   │       │   └── DemoController.java
│   │       └── resources/
│   │           └── application.yaml
│   ├── pom.xml
│   └── Dockerfile
├── k8s/                          # Kubernetes manifests
│   ├── namespace.yaml
│   ├── app-deployment.yaml
│   └── load-generator.yaml
├── helm/                         # Helm values for DDOT
│   ├── ddot-gateway-values.yaml           # Standalone gateway
│   └── ddot-gateway-with-daemonset-values.yaml  # Gateway + DaemonSet
├── deploy.sh                     # Deployment script
├── cleanup.sh                    # Cleanup script
└── README.md
```

## 🔧 Configuration Options

### Standalone Gateway (Recommended for this demo)

Uses `helm/ddot-gateway-values.yaml`:
- Apps send OTLP directly to gateway
- Simpler setup, fewer moving parts
- Good for getting started

### Gateway + DaemonSet

Uses `helm/ddot-gateway-with-daemonset-values.yaml`:
- DaemonSet agents on each node collect and forward to gateway
- Better for large-scale production deployments
- Supports additional features like Live Container Monitoring

## 🔍 Demo App Endpoints

| Endpoint | Description |
|----------|-------------|
| `GET /api/hello?name=X` | Simple hello endpoint |
| `GET /api/work` | Simulates work with random latency (50-500ms) |
| `GET /api/chain?depth=N` | Creates nested trace spans |
| `GET /api/risky` | 30% chance of failure (for error tracing) |
| `GET /api/health` | Health check |

## 📊 What You'll See in Datadog

1. **Service Map**: `otel-demo` service connected to Datadog
2. **Traces**: Complete distributed traces with spans
3. **Latency Metrics**: P50, P90, P99 latencies
4. **Error Tracking**: Failed requests from `/api/risky`
5. **Resource Attributes**: `deployment.environment=sandbox`, etc.

## 🧹 Cleanup

```bash
chmod +x cleanup.sh
./cleanup.sh
```

## 📚 References

- [DDOT Collector Documentation](https://docs.datadoghq.com/opentelemetry/setup/ddot_collector/)
- [Kubernetes Gateway Install](https://docs.datadoghq.com/opentelemetry/setup/ddot_collector/install/kubernetes_gateway/)
- [OpenTelemetry Java Agent](https://opentelemetry.io/docs/languages/java/automatic/)
- [Datadog APM](https://docs.datadoghq.com/tracing/)

## 🐛 Troubleshooting

### No traces appearing in Datadog

1. Check gateway logs for errors:
   ```bash
   kubectl logs -n datadog -l app=datadog-otel-agent-gateway
   ```

2. Check app logs for OTEL agent startup:
   ```bash
   kubectl logs -n otel-demo -l app=otel-demo-app | grep -i otel
   ```

3. Verify the OTLP endpoint is reachable:
   ```bash
   kubectl exec -n otel-demo deploy/otel-demo-app -- \
     curl -v http://datadog-otel-agent-gateway.datadog.svc.cluster.local:4317
   ```

### Gateway pods not starting

Check if the Datadog API key is set correctly:
```bash
kubectl get secret -n datadog datadog -o jsonpath='{.data.api-key}' | base64 -d
```

### Connection refused errors in app logs

The gateway may not be ready yet. Wait a few moments and check:
```bash
kubectl get pods -n datadog -w
```

