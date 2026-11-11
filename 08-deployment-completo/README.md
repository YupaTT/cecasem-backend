# 08 · Deployment completo

Un Nginx (`nginx:1.30-alpine`) que sirve un `index.html` guardado en un ConfigMap, con todo lo que suele llevar un Deployment real: ServiceAccount, variables desde ConfigMap y Secret, requests/limits, las tres probes y volúmenes. El `06-deployment.yaml` está comentado campo por campo.

## Archivos

| Archivo | Qué es |
|---|---|
| `00-namespace.yaml` | Namespace `test-namespace` (todo lo demás vive aquí) |
| `01-serviceaccount.yaml` | ServiceAccount `web`: sin ella el Deployment no crea Pods |
| `02-configmap-comun.yaml` | ConfigMap `comun`: se usa una sola clave (`configMapKeyRef`) |
| `03-configmap-web-env.yaml` | ConfigMap `web-env`: todas sus claves como variables (`envFrom`) |
| `04-configmap-web.yaml` | ConfigMap `web-config`: `index.html` y `nginx.conf`, montados como archivos. El `nginx.conf` define `/salud/viva` y `/salud/lista` |
| `05-secret.yaml` | Secret `web-secret` con un valor de prueba |
| `06-deployment.yaml` | El Deployment, comentado línea por línea |

## Aplicarlo

Los archivos llevan número porque `kubectl apply -f <carpeta>/` los aplica en orden alfabético: el namespace primero y el Deployment al final.

```bash
kubectl apply -f 08-deployment-completo/
kubectl rollout status deployment/web -n test-namespace
kubectl get all -n test-namespace          # 3 pods web-…, Running y 1/1
kubectl port-forward -n test-namespace deploy/web 8000:80
# http://localhost:8000  ·  /salud/viva  ·  /salud/lista
```

Si la primera vez sale `namespaces "test-namespace" not found`, vuelve a ejecutar el `apply`: el namespace ya quedó creado.

## Probar las probes

```bash
POD=$(kubectl get pod -n test-namespace -l app=web -o name | head -1)

kubectl exec -n test-namespace $POD -- touch /tmp/no-listo   # readiness falla → sale del Service, NO se reinicia
kubectl get pods -n test-namespace                          # READY 0/1
kubectl exec -n test-namespace $POD -- rm /tmp/no-listo

kubectl exec -n test-namespace $POD -- touch /tmp/colgado    # liveness falla → kubelet reinicia el contenedor
kubectl get pods -n test-namespace -w                       # RESTARTS sube a 1
```

## Limpiar

```bash
kubectl delete namespace test-namespace
```

---

# Chuleta para la prueba técnica

En la prueba te dan una PC que no es tuya: no vas a tener alias ni archivos. Lo que cuenta es lo que sepas de memoria y lo que puedas sacar de `--help` y `kubectl explain`, que funcionan sin internet.

## 1. Al sentarte (1 minuto)

```bash
alias k=kubectl
export do="--dry-run=client -o yaml"
source <(kubectl completion bash); complete -F __start_kubectl k   # TAB autocompleta
echo 'set ts=2 sw=2 et' >> ~/.vimrc                                  # YAML con 2 espacios en vim
```

Antes de cada tarea, mira en qué clúster y namespace estás:

```bash
kubectl config get-contexts
kubectl get ns
kubectl config set-context --current --namespace=test-namespace
```

## 2. No escribas YAML a mano: genéralo

`--dry-run=client -o yaml` imprime el YAML sin crear nada.

```bash
k create deployment web --image=nginx:1.30-alpine --replicas=3 --port=80 -n test-namespace $do > d.yaml
k run nginx --image=nginx --port=80 $do                          # Pod suelto
k expose deployment web --port=80 --target-port=80 $do           # Service
k create configmap web-env --from-literal=LOG_LEVEL=info $do
k create configmap web-config --from-file=index.html --from-file=nginx.conf $do
k create secret generic web-secret --from-literal=API_KEY=123 $do
k create namespace test-namespace $do
k create serviceaccount web $do
k create job migra --image=busybox -- echo hola $do
k create cronjob backup --image=busybox --schedule="0 2 * * *" -- echo backup $do
k create ingress web --class=nginx --rule="web.local/*=web:80" $do
```

Con `k create deployment` ya tienes la mitad del `06-deployment.yaml` (metadata, replicas, selector, template, imagen, puerto).

## 3. Agregar cosas sin editar el YAML

Sobre el Deployment ya creado en el clúster:

| Lo que piden | Comando | Sección del 06 |
|---|---|---|
| Una variable | `k set env deploy/web APP_NOMBRE=roadmap` | `env` |
| Todo un ConfigMap como variables | `k set env deploy/web --from=configmap/web-env` | `envFrom` |
| Todo un Secret como variables | `k set env deploy/web --from=secret/web-secret` | `secretKeyRef` |
| Requests y limits | `k set resources deploy/web --requests=cpu=50m,memory=32Mi --limits=memory=64Mi` | `resources` |
| ServiceAccount | `k set serviceaccount deploy/web web` | `serviceAccountName` |
| Cambiar la imagen | `k set image deploy/web nginx=nginx:1.31-alpine` | `image` |
| Escalar | `k scale deploy/web --replicas=5` | `replicas` |
| Exponerlo | `k expose deploy/web --port=80` | (crea el Service) |

**Probes, volúmenes y `strategy` no tienen comando en `kubectl`**: se editan en el YAML. Sácalos de:

```bash
k explain pod.spec.containers.livenessProbe.httpGet
k explain pod.spec.volumes.configMap
k explain deploy.spec.strategy
k explain deploy.spec --recursive | less
k create deployment --help        # al final de cada --help hay ejemplos listos
k edit deploy/web                 # editar en vivo
```

O cópialos de kubernetes.io/docs si te dejan abrirla.

## 4. Flujo típico

1. `k create deployment ... $do > d.yaml`
2. Agrega a mano lo que falte (probes, volúmenes, `envFrom`)
3. `k apply -f d.yaml`
4. `k get pods` → si falla, `k describe pod <pod>`

## 5. Diagnosticar ("esto está roto, arréglalo")

```bash
k get events --sort-by=.lastTimestamp
k describe pod <pod>              # la sección Events, al final
k logs <pod> --previous           # logs del contenedor que se cayó
k exec -it <pod> -- sh
k get endpoints <svc>             # vacío = el selector del Service no coincide con los labels del Pod
k rollout status deploy/web
k rollout undo deploy/web
```

| Estado del Pod | Causa típica |
|---|---|
| `ImagePullBackOff` | Imagen o tag mal escritos, o falta el imagePullSecret |
| `CreateContainerConfigError` | No existe el ConfigMap o Secret que referencia |
| `CrashLoopBackOff` | La app arranca y muere: mira `logs --previous` |
| `Pending` | No hay nodo con recursos suficientes, o el PVC no se enlaza |
| `OOMKilled` | Superó `limits.memory` |

## 6. Pregunta antes de la prueba

- ¿Hay internet? ¿Puedo abrir kubernetes.io/docs?
- ¿El clúster ya está armado o tengo que crearlo (minikube, kind)?
- ¿Qué editor hay: vim, nano, VS Code?

## Práctica

Abre una terminal limpia (`bash --norc`), mueve esta carpeta a otro lado y reconstruye el `06-deployment.yaml` usando solo `kubectl --help`, `kubectl explain` y vim. Si lo logras en menos de 10 minutos, estás listo.
