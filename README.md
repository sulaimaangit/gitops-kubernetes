# GitOps on Kubernetes

A small Spring Boot API that gets to a local Kubernetes cluster only through git. A push to `main` is tested, scanned, published and deployed, without anyone running `kubectl`.

```mermaid
flowchart LR
    dev[Developer] -->|push| git[(Git, main)]

    subgraph actions[GitHub Actions]
        test[Test] --> build[Build] --> scan[Scan] --> publish[Publish]
    end

    git --> test
    publish --> ghcr[(Container registry)]
    publish -->|commits the new tag| git

    subgraph cluster[kind cluster]
        argo[Argo CD] --> devns[demo-dev<br>1 pod]
        argo --> prodns[demo-prod<br>2 to 6 pods]
    end

    git -->|checked every minute| argo
    ghcr -->|image| devns & prodns
```

The arrow from git to the cluster is the point: **the cluster pulls**. GitHub has no access to the cluster and holds no key for it.

## Run it

You need Docker with about 4 GB of memory, [kind](https://kind.sigs.k8s.io) and `kubectl`. On Windows, use Git Bash.

```
bash cluster/up.sh
```

This creates a cluster with three nodes, installs Argo CD and applies one file, `deploy/argocd/root.yaml`. Argo CD finds everything else in git. The first run downloads all images, which took over 6 minutes on my connection.

```
kubectl get applications -n argocd
kubectl port-forward -n demo-prod svc/demo-api 8080:80     # then open http://localhost:8080/api/version
```

To use it for your own copy, replace `sulaimaangit/gitops-kubernetes` in `deploy/`. Remove everything with `kind delete cluster --name gitops`.

## How a change is released

| Step | Who |
|---|---|
| 1. Merge to `main` | You |
| 2. Test, check the chart, build, scan, publish | [`ci.yml`](.github/workflows/ci.yml) |
| 3. Write the new tag to `deploy/envs/dev/values.yaml` | `ci.yml` |
| 4. Roll it out to dev | Argo CD |
| 5. Change the tag in `deploy/envs/prod/values.yaml` | A pull request from [`promote.yml`](.github/workflows/promote.yml), merged by you |
| 6. Roll it out to prod | Argo CD |

Prod gets exactly the image that ran in dev. Nothing is built again.

`promote.yml` is started by hand under Actions. It needs *Settings > Actions > General > Allow GitHub Actions to create and approve pull requests*.

### Rollback

```
git revert <the commit that changed the tag>
git push
```

`kubectl rollout undo` would not last: Argo CD puts back what git says. That is on purpose, so git always shows what is running and who changed it.

## What the chart sets up

| | Why |
|---|---|
| Three kinds of probes on their own port | Startup gives the JVM time, readiness decides about traffic, liveness restarts a stuck pod |
| Rolling update that never goes below the wanted number of pods | No failed requests during an update |
| A 5-second pause before stopping | Other nodes need a moment to notice that a pod is going away |
| Autoscaling from 2 to 6 pods at 70% CPU | Follows the load |
| Network policy | Only labelled pods in the same namespace may call the API, and the API may call nothing |
| Not root, read-only disk, no extra rights | Enforced by the namespace, so a pod that breaks the rule does not start |
| Memory and CPU limits | One pod cannot starve the others |
| Disruption budget | At least one pod stays up while a node is emptied |

## Design decisions

- **Health checks have their own port.** They used to share one with the API and waited in the same queue. Under load, a pod that was only busy looked dead, lost its traffic, and pushed the rest onto its neighbour. A load test showed this.
- **Tags name a commit, never `latest`.** `sha-8377e17` says exactly what is running, and going back means naming an older one.
- **The scan runs before publishing.** The very first run stopped here, with 19 serious findings in the base image's system packages. The image now installs their fixes, and that step is never cached.
- **Settings live next to the code.** One repository is easier to follow for one service. With several teams, the `deploy` folder would get its own, with its own permissions.
- **The chart leaves out `replicas` when autoscaling is on.** Otherwise Argo CD and the autoscaler would keep undoing each other.
- **Actions are pinned to a commit,** because a tag can be moved to other code.

## Tests

```
cd app && ./mvnw test
bash tests/load.sh scale demo-prod       # makes the autoscaler add pods
bash tests/load.sh rollout demo-prod     # steady requests: change something meanwhile
bash tests/network.sh demo-prod
```

## Measured

On a Windows 11 PC with Docker limited to 10 GB and 14 CPUs. The load generator runs in the same cluster, so treat these as a check of the behaviour, not as a capacity figure. Every request opens a new connection, which is the harder case.

**Updates and rollbacks**

| | Result |
|---|---|
| Release to prod, from `git push` until only new pods were left | 2 min 43 s, of which 25 s was one node downloading the image |
| Rollback with `git revert`, measured the same way | 79 s |
| Three updates in a row at 200 requests a second | 0 of 34,000 failed |
| The same load without an update, for comparison | 0 of 18,001 failed |
| Scaling dev by hand to 3 pods | Argo CD was back at 1 after 3 s |

One request did fail. The release and the rollback ran under one 5.5-minute load of 33,001 requests, and one of those ended with a connection reset. No pod was starting or stopping at that moment, the last change was a minute old, and the two runs above did not show it again. I have not found the cause.

**Autoscaling**

| Load | Pods | Failed | Slowest request |
|---|---|---|---|
| 60 a second | 2 to 4 after 32 s | 0 of 7,174 | 2.8 s |
| 160 a second | 3 to 6 after 39 s | 0 of 18,338 | 9.7 s |

Half of all requests took 5 ms or less in both runs. The slow ones came while the new pods were still starting. In the first run, it took about 2 minutes after the load to get back to 2 pods.

## Limits

- The cluster is on one PC, so three nodes are still one machine.
- Argo CD asks git once a minute, because GitHub cannot reach a cluster on a home network. With a webhook it would be immediate.
- New pods need time to start. During a sudden burst some requests take seconds until they are ready.
- `metrics-server` runs with a flag that accepts kind's self-signed certificates. Do not copy that to a real cluster.
- There is no Ingress or TLS: the API is reached from inside the cluster, or with `port-forward`.
- The scan runs only when the app changes. A new vulnerability in an old image is not noticed until then.
