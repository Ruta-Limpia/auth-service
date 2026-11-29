# Uso de IA · Daniel Retamal (auth-service)



Usé **Claude Code**  como apoyo, principalmente para la parte de infraestructura (Docker, Swarm y AWS), que era lo más nuevo para mí. Me sirvió para generar una base de los archivos de configuración, entender errores y repasar conceptos antes de la defensa.

## Etapas en que la usé

| Etapa | Apoyo de la IA | Lo que hice yo |
|---|---|---|
| Planificación | Comparar el repositorio con la rúbrica de la EP3 | Definí las prioridades y el orden de trabajo |
| Docker y Swarm | Base del Dockerfile, del `docker-stack.yml` y de los scripts del cluster | Creé y configuré las 2 EC2 (manager y worker), la Elastic IP y el security group; levanté el Swarm, probé el escalado y la actualización sin caída |
| Pipeline CI/CD | Base del workflow de GitHub Actions | Configuré los secretos y variables en GitHub, actualicé las credenciales del Learner Lab en cada sesión y revisé cada ejecución hasta dejar los 6 jobs en verde |
| Serverless | Base del productor SQS, la Lambda y el `serverless.yml` | Decidí el evento a usar (login fallido y registro), la alerta por correo con SNS y usar Serverless Framework, como lo vimos en clases; configuré y confirmé la suscripción del correo |
| Pruebas y errores | Ayuda para interpretar logs y mensajes de error | Hice las pruebas con `curl`, revisé CloudWatch, SQS y la EC2, y fui corrigiendo los problemas hasta que el flujo completo funcionó |

## Prompts principales

1. *"Adjunto rúbrica para evaluación 3, quiero que me digas en cuánto estamos cumpliendo y qué debemos mejorar."*
2. *"¿Vas a crear el archivo serverless?"* (adjunté el `serverless.yml` que mostró el profesor en clases, para usar la misma estructura)
3. *"No me llegó ningún correo de alerta login fallido AWS, ajusté las variables en GitHub y confirmé la suscripción en AWS."*

## Problemas que resolví

- **El deploy se quedaba pegado.** Revisando en la EC2 vi que el servicio no respondía en `localhost` a través del routing mesh de Docker 29; se cambió la verificación para usar la IP del nodo.
- **El token para unir nodos al Swarm aparecía en los logs de GitHub Actions.** Lo detecté, se ocultó en el script y roté el token en el manager.
- **No llegaba el correo de alerta.** La variable `ALERT_EMAIL` la había creado como Secret en vez de Variable; la corregí y volví a correr el pipeline.
- **La Lambda dejó de procesar mensajes** después de reiniciar el Learner Lab, porque el disparador SQS quedó deshabilitado; lo volví a habilitar.

## Cómo validé el trabajo

- Pipeline completo en verde: build y tests, imagen Docker, publicación en ECR, despliegue serverless, deploy en Swarm y prueba e2e.
- Pruebas manuales con `curl` a través del API Gateway: registro, login y 3 intentos fallidos, con el correo de alerta recibido.
- Estudié el código y la configuración para poder explicarlos en el video y en la defensa.

## Cuidados

- No compartí con la IA las llaves de AWS ni contraseñas; los secretos quedaron en GitHub Secrets y en los secretos de Swarm.
- Revisé y probé los cambios antes de hacer cada commit.
