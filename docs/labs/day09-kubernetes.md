# Day 9 · Container Orchestration with Kubernetes

!!! abstract "Goal"
    Run a real multi-node Kubernetes cluster locally, deploy the Day 8 app, and see each orchestration promise happen: self-healing, scaling, service discovery, load balancing, rolling updates and rollbacks, config and secrets.

**Time:** 4–5 hours · **Where:** host terminal with [kind](https://kind.sigs.k8s.io/) + `kubectl` · **Files:** [`labs/day09-kubernetes/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day09-kubernetes)

## Setup

```bash
kind create cluster --name lab --config labs/day09-kubernetes/kind-config.yaml
kubectl cluster-info --context kind-lab

# the Day 8 image → into the cluster nodes (kind can't see your local images otherwise)
docker build -t visit-counter:1.0 labs/day08-docker
kind load docker-image visit-counter:1.0 --name lab
```

??? note "`kind-config.yaml`"
    ```yaml
    --8<-- "labs/day09-kubernetes/kind-config.yaml"
    ```

---

## Exercise 1 · Architecture tour

- [ ] Find every control-plane component and every node component **running in your cluster**, and say what each one does.

```bash
kubectl get nodes -o wide
kubectl get pods -n kube-system -o wide
kubectl get --raw='/readyz?verbose' | tail -5
docker exec lab-control-plane ls /etc/kubernetes/manifests     # static pods run by the kubelet
docker exec lab-worker crictl ps                                 # containers via the CRI (containerd)
```

```mermaid
flowchart LR
  subgraph CP[Control plane]
    API[kube-apiserver<br/>the only door; REST + auth]
    ETCD[(etcd<br/>cluster state)]
    SCH[kube-scheduler<br/>picks a node for new pods]
    CM[controller-manager<br/>reconcile loops: Deployment, ReplicaSet, Node...]
    API <--> ETCD
    SCH --> API
    CM --> API
  end
  subgraph N1[Worker node]
    KL[kubelet<br/>runs pods via CRI] --> CR[containerd]
    KP[kube-proxy<br/>Service → iptables/IPVS rules]
  end
  KL --> API
  KP --> API
  U[kubectl] --> API
```

??? question "Interview: what happens when you run `kubectl apply -f deployment.yaml`?"
    1. kubectl sends the object to the **API server**, which authenticates you, authorizes you (RBAC), runs admission controllers, validates the object and persists it to **etcd**.
    2. The **Deployment controller** sees a new Deployment and creates a **ReplicaSet**.
    3. The ReplicaSet controller creates N **Pod** objects, which have no node yet.
    4. The **scheduler** binds each pod to a node based on resource requests, affinity and taints.
    5. That node's **kubelet** sees the pod, pulls the image through the CRI, sets up networking through the CNI, starts the containers and runs the probes.
    6. When the pod is ready, the **EndpointSlice** controller adds its IP to the Service, and **kube-proxy** on every node updates its rules.

## Exercise 2 · `kubectl` essentials

```bash
kubectl api-resources | head -20
kubectl explain deployment.spec.strategy --recursive | head -20
kubectl config get-contexts; kubectl config current-context
kubectl config set-context --current --namespace=shop       # default namespace for later commands
```

## Exercise 3 · A bare Pod (and why you never use one)

- [ ] Run a bare pod, exec into it, port-forward to it, then delete it. Nothing brings it back.

```bash
kubectl run tmp --image=nginx:1.27-alpine --port=80
kubectl get pod tmp -o wide; kubectl describe pod tmp | tail -10
kubectl exec -it tmp -- sh -c 'hostname; cat /etc/resolv.conf'
kubectl port-forward pod/tmp 8088:80 &  sleep 2; curl -s localhost:8088 | head -4; kill %1
kubectl delete pod tmp; kubectl get pods       # gone for good: no controller owns it
```

## Exercise 4 · Deploy the app: Namespace, ConfigMap, Secret, Deployment, Service

=== "30-web.yaml"
    ```yaml
    --8<-- "labs/day09-kubernetes/manifests/30-web.yaml"
    ```
=== "10-config.yaml"
    ```yaml
    --8<-- "labs/day09-kubernetes/manifests/10-config.yaml"
    ```
=== "20-redis.yaml"
    ```yaml
    --8<-- "labs/day09-kubernetes/manifests/20-redis.yaml"
    ```
=== "00-namespace.yaml"
    ```yaml
    --8<-- "labs/day09-kubernetes/manifests/00-namespace.yaml"
    ```

- [ ] Apply everything and wait for the rollout.
- [ ] Follow the ownership chain: Deployment → ReplicaSet → Pods (`ownerReferences`).
- [ ] Hit the NodePort a few times. Different `host` values = load balancing across pods.

```bash
kubectl apply -f labs/day09-kubernetes/manifests/
kubectl -n shop rollout status deploy/web
kubectl -n shop get deploy,rs,pods,svc -o wide
kubectl -n shop get pod -l app=web -o jsonpath='{.items[0].metadata.ownerReferences[0].kind}{"\n"}'
for i in $(seq 6); do curl -s localhost:30080 | grep -o '"host":"[^"]*"'; done
```

!!! warning "Real gotcha you might hit: `CreateContainerConfigError`"
    With `runAsNonRoot: true`, the image must declare a **numeric** `USER` (e.g. `USER 10001`). With `USER app` the kubelet can't prove the user isn't root and refuses to start the container. The Day 8 Dockerfile uses a numeric UID for exactly this reason.

## Exercise 5 · Services & service discovery

- [ ] From a debug pod, reach `web` by DNS name: short, namespaced and fully qualified.
- [ ] Look at the Service's endpoints: they're the pod IPs.
- [ ] Explain why a `LoadBalancer` service stays `<pending>` on kind.

```bash
kubectl -n shop run debug --rm -it --image=nicolaka/netshoot -- bash
  # inside:
  curl -s web | jq .host; curl -s web.shop.svc.cluster.local | jq .host
  nslookup web; nslookup redis
  exit
kubectl -n shop get endpointslices -l kubernetes.io/service-name=web -o wide
kubectl -n shop port-forward svc/web 8089:80 &  sleep 2; curl -s localhost:8089; kill %1
kubectl -n shop expose deploy web --name web-lb --type LoadBalancer --port 80 --target-port 8000
kubectl -n shop get svc web-lb      # EXTERNAL-IP <pending>: no cloud controller to create an LB
```

| Type | Reachable from | How |
|---|---|---|
| `ClusterIP` | Inside the cluster | Virtual IP + DNS name |
| `NodePort` | `<any-node-IP>:30000-32767` | ClusterIP + a port opened on every node |
| `LoadBalancer` | The internet | NodePort + a cloud LB (ELB/ALB, Azure LB…) provisioned by the cloud controller |
| `Ingress` (Day 12) | The internet, at L7 | One LB, routing by host/path to many services |

## Exercise 6 · Self-healing

- [ ] Delete a pod and watch it get replaced.
- [ ] Kill the app process inside a container and watch the **restart count** go up.
- [ ] Break the readiness probe and see the pod drop out of the Service **without** restarting.

```bash
kubectl -n shop get pods -w &                     # watch in the background
kubectl -n shop delete $(kubectl -n shop get pod -l app=web -o name | head -1)
sleep 10; kill %1
POD=$(kubectl -n shop get pod -l app=web -o name | head -1)
kubectl -n shop exec $POD -- python -c "import os,signal; os.kill(1, signal.SIGTERM)"; sleep 8   # (SIGKILL to PID 1 from inside its own namespace is ignored!)
kubectl -n shop get $POD                            # RESTARTS 1
kubectl -n shop patch deploy web --type=json -p='[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/nope"}]'
kubectl -n shop get pods                              # new pod 0/1 READY; the old ones keep serving (maxUnavailable 0)
kubectl -n shop rollout undo deploy/web
```

## Exercise 7 · Scaling

```bash
kubectl -n shop scale deploy web --replicas=6 && kubectl -n shop get pods -o wide   # spread across 2 workers
kubectl -n shop scale deploy web --replicas=3
```

- [ ] Explain how the **HorizontalPodAutoscaler** would do this automatically (it needs metrics-server and resource requests), and the difference from the **Cluster Autoscaler** / Karpenter (which add *nodes*).

## Exercise 8 · Rolling update & rollback

- [ ] Roll out "v2" (change the version env var) and watch pods get replaced one at a time.
- [ ] Roll out a **broken** image. The rollout stalls, but the old pods keep serving. Roll back.

```bash
kubectl -n shop set env deploy/web APP_VERSION=2.0.0
kubectl -n shop annotate deploy/web kubernetes.io/change-cause="v2.0.0: new version string" --overwrite
kubectl -n shop rollout status deploy/web
for i in $(seq 3); do curl -s localhost:30080 | grep -o '"version":"[^"]*"'; done

kubectl -n shop set image deploy/web web=visit-counter:does-not-exist
kubectl -n shop get pods                                 # ErrImagePull / ImagePullBackOff
curl -s localhost:30080 | grep -o '"version":"[^"]*"'   # still serving 2.0.0 ✓
kubectl -n shop rollout history deploy/web
kubectl -n shop rollout undo deploy/web                  # or: --to-revision=N
kubectl -n shop rollout status deploy/web
```

??? question "Interview: why didn't editing the ConfigMap roll the pods?"
    Environment variables are read **when the container starts**. Changing a ConfigMap doesn't restart pods. Either `kubectl rollout restart`, or put a hash of the config in a pod-template annotation (what Helm/Kustomize `configMapGenerator` do) so a config change produces a new ReplicaSet. ConfigMaps mounted as **volumes** do update in place, after a delay.

## Exercise 9 · ConfigMaps & Secrets

```bash
kubectl -n shop get secret web-secret -o jsonpath='{.data.API_KEY}' | base64 -d; echo    # not encrypted!
kubectl -n shop exec deploy/web -- env | grep -E "API_KEY|APP_VERSION|REDIS"
kubectl -n shop create configmap feature-flags --from-literal=NEW_CHECKOUT=true --dry-run=client -o yaml
```

- [ ] Explain how to protect Secrets for real: encryption at rest (KMS), RBAC on `secrets`, and External Secrets Operator / Sealed Secrets / CSI driver pulling from Vault or a cloud secrets manager.

## Exercise 10 · Namespaces, quotas & node maintenance

```bash
kubectl create namespace team-a
kubectl -n team-a create quota small --hard=pods=2,requests.cpu=200m,requests.memory=256Mi
kubectl -n team-a create deployment q --image=nginx:1.27-alpine --replicas=4
kubectl -n team-a describe rs | grep -A3 Events        # "exceeded quota" (pods without requests are rejected too)
kubectl -n team-a get events --sort-by=.lastTimestamp | tail -3

kubectl cordon lab-worker2                              # no new pods here
kubectl drain lab-worker2 --ignore-daemonsets --delete-emptydir-data
kubectl -n shop get pods -o wide                        # everything moved to lab-worker
kubectl uncordon lab-worker2
```

## Managed Kubernetes & alternatives

| | What you manage | Notes |
|---|---|---|
| **EKS / AKS / GKE** | Worker nodes (or none, with Fargate/Autopilot), add-ons | The provider runs the control plane, etcd backups and upgrades |
| **ECS (+ Fargate)** | Task definitions, services | AWS-native, simpler, not Kubernetes |
| **Nomad** | Everything | Single binary; also runs VMs and plain binaries |
| **Cloud Run / App Runner** | Just the container | Serverless containers, scale to zero |

## Cleanup (keep the cluster if you're doing Day 10 or 12 next)

```bash
kubectl delete namespace shop team-a
kind delete cluster --name lab
```

## Check yourself

- [ ] I can draw the architecture and trace a `kubectl apply` through it.
- [ ] I can explain Pod vs ReplicaSet vs Deployment, the Service types, and probes (readiness vs liveness vs startup).
- [ ] I can do and explain a rolling update and a rollback, and describe what `maxSurge`/`maxUnavailable` control.
