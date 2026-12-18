# NovaServices — TP CI/CD

NovaServices est une API Flask de démonstration qui expose une liste de tickets et deux routes de contrôle, `/health` et `/version`. Le TP suit le parcours du code jusqu’au déploiement d’une image Docker en préproduction et à la vérification d’un retour arrière. Le travail de groupe a commencé dans le [dépôt d’origine](https://github.com/fatousy15/novaservices-tp). Ce fork regroupe les liens vers les preuves des deux dépôts.

## Lancer l’application et ses tests

Depuis la racine du dépôt, dans un environnement Python 3.12, installez les dépendances et lancez les tests.

```bash
python -m pip install -r requirements.txt
python -m pytest -q
python app.py
```

L’API écoute sur le port 8000. Les tests couvrent la disponibilité, la version, les tickets et la réponse 404 d’une route inconnue.

| Route | Vérification |
| --- | --- |
| `GET /health` | HTTP 200 et statut `ok` |
| `GET /version` | Version annoncée par l’application. Pour une image publiée par la CI, elle correspond au commit Git |
| `GET /tickets` | Liste des tickets de démonstration |

## Avancement et preuves

| Étapes | État observé | Preuves |
| --- | --- | --- |
| **1 à 5. Choix de l’application, préparation, exécution locale et tests** | API NovaServices retenue. La CI confirme l’installation des dépendances et l’exécution des quatre tests. La fiche de choix et les vérifications faites sur les postes du binôme restent à joindre au rendu si elles sont disponibles. | [Code et routes](app.py), [dépendances](requirements.txt), [tests](tests/test_app.py) |
| **6 et 7. Pull request et intégration continue** | La branche de travail a été intégrée via une pull request. La CI exécute les tests sur les pull requests vers `main` et sur les pushs dans `main`. | [Pull request initiale](https://github.com/fatousy15/novaservices-tp/pull/1), [workflow](.github/workflows/ci-cd.yml) |
| **8. Régression puis correction** | La régression volontaire sur `/health` a fait échouer le job de tests. La correction a rétabli une CI verte. | [Exécution en échec](https://github.com/fatousy15/novaservices-tp/actions/runs/42230023412), [commit de correction](https://github.com/fatousy15/novaservices-tp/commit/df2d6a946c8fbb0ae363eefd074099ae87670d56), [exécution réussie](https://github.com/fatousy15/novaservices-tp/actions/runs/42233383772) |
| **9. Construction et vérification Docker** | La CI a construit l’image, démarré le conteneur et vérifié la réponse de `/health`. Le fork vérifie aussi la valeur de `/version`. | [Première validation Docker](https://github.com/fatousy15/novaservices-tp/actions/runs/42245519868), [validation sur le fork](https://github.com/Enlight-stack/novaservices-tp/actions/runs/50260653219) |
| **10. Publication GHCR** | Après validation de l’image, le job de publication l’a exportée vers GHCR sous le tag du commit. Le digest est consigné ci-dessous. | [Publication dans le dépôt d’origine](https://github.com/fatousy15/novaservices-tp/actions/runs/49164069660/job/151239562952), [publication dans le fork](https://github.com/Enlight-stack/novaservices-tp/actions/runs/50260653219/job/155018529495) |
| **11. Préparer la cible** | VM Ubuntu et Docker opérationnels. Connexion SSH depuis Windows, téléchargement GHCR et test manuel du conteneur vérifiés avec l’image du dépôt d’origine. La connexion SSH depuis le runner GitHub Actions reste à valider. | La VM a renvoyé `{"status":"ok"}` sur `/health` et la version `b2a8dd41a8068591215201831f27abcf23353fa6` sur `/version`. |
| **12. Déploiement automatique** | Job de déploiement et script intégrés. Première exécution sur la VM par GitHub Actions à effectuer. | [Intégration Tailscale](https://github.com/Enlight-stack/novaservices-tp/pull/1), [script](deploy.sh) |
| **13. Mise à jour et rollback** | Déploiement de la V2, simulation d’échec et vérification du retour à la version fonctionnelle à effectuer. | Les journaux du déploiement de la V2 et du rollback seront ajoutés après la démonstration. |

## Image de référence du fork

- **Tag** `ghcr.io/enlight-stack/novaservices-tp-preprod:60aa80eab332eac69394742601cd634f319a318c`
- **Référence immuable** `ghcr.io/enlight-stack/novaservices-tp-preprod@sha256:602a355559e21fbaa541811fac26cf852d3d974e5b916d454fd066cec6f05b62`

Le workflow lance les tests et vérifie le conteneur sur les pull requests. Une mise à jour de `main` déclenche aussi la publication de l’image vérifiée. Le job de préproduction se connecte à la VM en SSH via Tailscale quand la configuration de déploiement est activée. Il contrôle ensuite `/health` et `/version`.
