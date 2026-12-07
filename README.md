# auth-service

[![CI/CD auth-service](https://github.com/Ruta-Limpia/auth-service/actions/workflows/ci-cd.yml/badge.svg)](https://github.com/Ruta-Limpia/auth-service/actions/workflows/ci-cd.yml)

Microservicio de usuarios y login de **RutaLimpia**. Se encarga de registrar usuarios, hacer el login y entregar el token (JWT) que después usan los otros servicios: solicitudes, flota y rutas.

## Equipo y responsabilidades

RutaLimpia es un sistema para gestionar el retiro de residuos, dividido en cuatro microservicios. Cada integrante desarrolló y desplegó uno:

| Integrante | Microservicio | Responsabilidad |
|---|---|---|
| Daniel Retamal Araya | [auth-service](https://github.com/Ruta-Limpia/auth-service) | Usuarios, roles y login. Emite el JWT que validan los demás. Alerta por correo los logins fallidos |
| Jose Galvez Curin | [solicitudes-service](https://github.com/Ruta-Limpia/solicitudes-service) | Solicitudes de retiro y folios. Avisa por correo las solicitudes nuevas y los retiros fallidos |
| Marcelo Perez Vergara | [flota-service](https://github.com/Ruta-Limpia/flota-service) | Camiones y su disponibilidad. Alerta cuando un camión queda fuera de servicio |
| Aleen San Martin Flores | [rutas-service](https://github.com/Ruta-Limpia/rutas-service) | Hojas de ruta y paradas. Consulta a solicitudes y flota por REST interno |

El uso de IA de cada integrante está documentado en el repositorio [doc](https://github.com/Ruta-Limpia/doc).

## Qué se usó

- Java 25
- Spring Boot 4.1.1
- MySQL 8
- Maven (viene incluido con `mvnw`, no hay que instalarlo)

## Requisitos previos

Para trabajar en local:

- Java 25
- Docker Desktop (para la base de datos)
- Git
- Postman (para probar)

Para desplegar en AWS:

- Un Learner Lab de AWS Academy activo
- 2 instancias EC2 Ubuntu (`auth-service` y `auth-service-worker`) con el mismo security group y el rol `LabInstanceProfile`
- Una Elastic IP en la EC2 manager
- Los secretos y variables de GitHub de la sección [Variables y secretos](#variables-y-secretos)

El paso a paso está en [docs/despliegue-aws.md](docs/despliegue-aws.md).

## Cómo está organizado el código

```
controller   recibe las peticiones
service      lógica del registro, login y usuarios
repository   acceso a la base de datos
model        las entidades Usuario y RegistroAcceso, y los enums
dto          datos que entran y salen de la API
security     token y filtros de seguridad
exception    manejo de errores
```

## Cómo levantarlo

### 1. Clonar el proyecto

```bash
git clone https://github.com/Ruta-Limpia/auth-service.git
cd auth-service
```

### 2. Levantar MySQL

Con Docker Desktop abierto:

```bash
docker run -d --name rl-mysql -p 3306:3306 -e MYSQL_ROOT_PASSWORD=root mysql:8
```

Solo se hace la primera vez. Después basta con `docker start rl-mysql`.

No hay que crear nada en la base: cuando el servicio arranca, crea la base `rl_auth`, las tablas `usuarios` y `registros_acceso` y carga tres usuarios de prueba.

### 3. Compilar con Maven

```bash
./mvnw clean package
```

Esto compila, corre los tests y deja el archivo `.jar` en la carpeta `target`. En PowerShell se usa `mvnw.cmd` en vez de `./mvnw`.

Otros comandos útiles:

```bash
./mvnw clean      # borra la carpeta target
./mvnw test       # solo corre los tests
./mvnw install    # genera el jar y lo guarda en el repositorio local de Maven
```

### 4. Ejecutar

```bash
./mvnw spring-boot:run
```

O con el jar:

```bash
java -jar target/auth-service-0.0.1-SNAPSHOT.jar
```

Queda corriendo en `http://localhost:8081`. Está listo cuando aparece `Started AuthServiceApplication`.

### 5. Revisar la base de datos

```bash
docker exec -it rl-mysql mysql -uroot -proot -e "SELECT id, nombre, email, rol, activo+0 AS activo FROM rl_auth.usuarios;"
```

### Todo con Docker (opcional)

También se puede levantar auth-service junto a su MySQL con Docker Compose. No hace falta tener Java: la imagen compila el proyecto adentro.

```bash
docker compose up -d --build
```

Para bajarlo: `docker compose down`. Si además quieres borrar los datos, usa `docker compose down -v`.

## Variables y secretos

### Variables del servicio

Se leen en `src/main/resources/application.properties`. Cada una tiene un valor por defecto pensado **solo para trabajar en local**; en producción se reemplazan:

| Variable | Para qué | En local (por defecto) | En producción (Swarm) |
|---|---|---|---|
| `DB_URL` | Conexión a MySQL | `localhost:3306/rl_auth` | `mysql:3306/rl_auth`, por la red overlay |
| `DB_USER` | Usuario de MySQL | `root` | `root` |
| `DB_PASSWORD` | Clave de MySQL | `root` | Secreto de Swarm `db_password` |
| `JWT_SECRET` | Clave con que se firman los tokens | Valor de desarrollo | Secreto de Swarm `jwt_secret` |
| `JWT_EXPIRATION_MINUTES` | Duración del token | `60` | `60` |
| `INTERNAL_API_KEY` | Clave de la ruta interna entre servicios | `rl-internal-dev` | Secreto de Swarm `internal_api_key` |
| `SEED_DATA` | Cargar los usuarios de prueba | `always` | `never` |
| `EVENTOS_COLA_URL` | URL de la cola SQS | vacía (no envía eventos) | La entrega el pipeline |
| `AWS_REGION` | Región de AWS | `us-east-1` | `us-east-1` |

En producción las tres claves se generan al azar en la EC2 la primera vez (la del JWT se puede fijar con el secreto `JWT_SECRET` de GitHub), quedan como **secretos de Swarm** (cifrados) y Spring las lee como archivos desde `/run/secrets`. No quedan en el código.

### Secretos y variables de GitHub

En **Settings > Secrets and variables > Actions**:

| Nombre | Tipo | Para qué |
|---|---|---|
| `AWS_ACCESS_KEY_ID` | Secret | Credencial temporal del Learner Lab |
| `AWS_SECRET_ACCESS_KEY` | Secret | Credencial temporal del Learner Lab |
| `AWS_SESSION_TOKEN` | Secret | Credencial temporal del Learner Lab |
| `JWT_SECRET` | Secret (opcional) | Clave JWT común para los 4 servicios, así un token de auth sirve en los demás. Si no está, se genera una en la EC2 |
| `ALERTA_EMAIL` | Variable | Correo que recibe las alertas de SNS |
| `SEED_DATA` | Variable (opcional) | `always` para cargar los usuarios de prueba. Por defecto `never`; no se usa en producción |
| `EC2_INSTANCE_NAME` | Variable (opcional) | Nombre de la EC2 manager, por defecto `auth-service` |
| `EC2_WORKER_NAME` | Variable (opcional) | Nombre de la EC2 worker, por defecto `auth-service-worker` |

Las credenciales del Learner Lab caducan cada vez que se reinicia el lab, así que hay que actualizarlas antes de desplegar.

### Seguridad

- En el repositorio **no hay credenciales reales**. Los únicos valores fijos son los de desarrollo local (clave `root`, el JWT de desarrollo, `rl-internal-dev` y los usuarios de prueba con clave `123456`), que **no se usan en producción**: ahí las claves son secretos de Swarm generados en la EC2 y no se cargan usuarios de prueba.
- Las contraseñas de los usuarios se guardan con **BCrypt** y nunca salen en las respuestas de la API.
- El token para unir nodos al Swarm no se imprime en los logs del pipeline.

## Usuarios de prueba

Todos tienen la clave `123456`.

| id | Email                   | Rol       |
|----|-------------------------|-----------|
| 1  | admin@rutalimpia.cl     | ADMIN     |
| 2  | conductor@rutalimpia.cl | CONDUCTOR |
| 3  | vecino@rutalimpia.cl    | VECINO    |

## Endpoints

| Método | Ruta                             | Quién puede usarlo  |
|--------|----------------------------------|---------------------|
| POST   | `/api/v1/auth/registro`          | cualquiera          |
| POST   | `/api/v1/auth/login`             | cualquiera          |
| GET    | `/api/v1/usuarios/me`            | usuario con token   |
| POST   | `/api/v1/usuarios`               | ADMIN               |
| GET    | `/api/v1/usuarios`               | ADMIN               |
| GET    | `/api/v1/usuarios/{id}`          | ADMIN               |
| PUT    | `/api/v1/usuarios/{id}`          | ADMIN               |
| DELETE | `/api/v1/usuarios/{id}`          | ADMIN               |
| GET    | `/api/v1/usuarios/{id}/accesos`  | ADMIN               |
| GET    | `/api/v1/internal/usuarios/{id}` | otros servicios     |
| GET    | `/actuator/health`               | cualquiera          |

Para las rutas con token se agrega el header `Authorization: Bearer <token>`. La ruta interna usa el header `X-Internal-Key`.

## Historial de accesos

Cada intento de login de un usuario registrado queda guardado en la tabla `registros_acceso`, con el resultado (`EXITOSO`, `CLAVE_INCORRECTA` o `CUENTA_INACTIVA`), la IP y la fecha. Los intentos fallidos también se guardan, aunque la respuesta sea 401.

Es una relación uno a muchos: un `Usuario` tiene muchos `RegistroAcceso` (`@OneToMany` en `Usuario` y `@ManyToOne` en `RegistroAcceso`). La llave foránea tiene `ON DELETE CASCADE`, así que al eliminar un usuario la base borra su historial.

El admin ve los últimos 20 intentos con `GET /api/v1/usuarios/{id}/accesos`.

Cuando algo falla, la respuesta siempre trae el mismo formato:

```json
{
  "timestamp": "2026-10-05T10:30:00",
  "status": 404,
  "error": "NOT_FOUND",
  "mensaje": "Usuario 15 no existe",
  "path": "/api/v1/usuarios/15"
}
```

## Imagen Docker

El `Dockerfile` tiene dos etapas:

1. **build:** usa el JDK y Maven para compilar. Primero copia solo el `pom.xml` y baja las dependencias, así esa capa queda en caché mientras no cambien las dependencias. Después separa el jar en capas con `jarmode=tools`.
2. **imagen final:** solo lleva el JRE y las capas del jar, ordenadas de la que menos cambia (dependencias) a la que más cambia (nuestro código). Cuando se cambia el código, solo se vuelve a subir una capa de unos 74 KB.

Además corre con un usuario sin privilegios (`spring`), tiene `HEALTHCHECK` contra `/actuator/health` y la JVM se ajusta a la memoria del contenedor. Pesa unos 430 MB, contra 600 MB de la versión anterior.

## Arquitectura

El diagrama general del sistema (los 4 microservicios, sus bases, los API Gateway, las colas y Lambdas, el Swarm y el pipeline) está en [docs/arquitectura](docs/arquitectura/RutaLimpia_arquitectura.png). El archivo `.drawio` se abre y edita en [draw.io](https://app.diagrams.net).

### Arquitectura cloud de auth-service

| Componente | Servicio de AWS | Para qué |
|---|---|---|
| Entrada pública | API Gateway (HTTP API `rl-auth-api-prod`) | HTTPS, solo rutas públicas, 20 peticiones por segundo |
| Cómputo | 2 EC2 con Docker Swarm (manager + worker) | 2 réplicas de auth-service y MySQL |
| Imágenes | Amazon ECR | Una imagen por commit, con escaneo de vulnerabilidades |
| Eventos | Amazon SQS (`rl-auth-eventos-prod`) + DLQ | Cola de logins fallidos y registros |
| Función | AWS Lambda Java 25 (`rl-auth-eventos-prod-alertas`) | Consume la cola y decide si alertar |
| Notificaciones | Amazon SNS (`rl-auth-alertas-prod`) | Envía el correo de alerta |
| Logs | Amazon CloudWatch | Logs de la Lambda y accesos al API Gateway |
| Despliegue | GitHub Actions + Serverless Framework | Pipeline de 6 jobs; la parte serverless se crea como código |

### Local vs. producción

| | Local | Producción (AWS) |
|---|---|---|
| Cómo se levanta | Docker Compose, en una máquina | Docker Swarm, en 2 EC2 |
| Réplicas | 1 | 2 (escalable), con start-first y rollback |
| Base de datos | MySQL en un contenedor, con usuarios de prueba | MySQL fijo en el manager, sin usuarios de prueba |
| Claves | Valores de desarrollo | Secretos de Swarm generados en la EC2 |
| Imagen | Se construye en el PC | Se descarga de Amazon ECR |
| Entrada | `http://localhost:8081` | API Gateway con HTTPS |
| Eventos | No se envían (sin cola) | SQS → Lambda → SNS |

## Docker Swarm

En producción corre en un cluster Docker Swarm sobre EC2: un manager, un worker opcional, 2 réplicas de auth-service y MySQL, con actualización sin caída y rollback automático. El detalle, los scripts y por qué se configuró así están en [docs/swarm.md](docs/swarm.md).

```bash
bash swarm/estado.sh        # nodos, servicios y réplicas
bash swarm/escalar.sh 4     # escalar a 4 réplicas
```

### Prueba de carga

`pruebas/carga.sh` manda muchos logins al mismo tiempo en tres escenarios (5, 20 y 50 peticiones simultáneas) y muestra para cada uno las peticiones por segundo, el tiempo promedio, el p95 y los errores. Se usa el login porque es lo más pesado del servicio (BCrypt). Sirve para comparar cómo responde con 2 y con 4 réplicas:

```bash
bash auth-service/pruebas/carga.sh      # en la EC2 manager, con 2 réplicas
bash auth-service/swarm/escalar.sh 4
bash auth-service/pruebas/carga.sh      # mismo escenario, con 4 réplicas
```

Por defecto le pega al puerto 8081 del nodo. Con `URL=https://...execute-api...` prueba a través del API Gateway, que limita a 20 peticiones por segundo: ahí las respuestas `429` son el gateway frenando la carga.

## Eventos, alertas y API Gateway

Cuando una cuenta acumula 3 intentos fallidos de login seguidos, llega un correo de alerta. auth-service publica cada login fallido y cada registro en una cola **SQS**. Una **Lambda** en Java 25 lee la cola y, cuando corresponde, avisa por **SNS**. Delante del servicio hay un **API Gateway** con HTTPS y límite de peticiones. Todo se crea con Serverless Framework (`lambda-alertas/serverless.yml`).

En local y en los tests no hay cola configurada, así que los eventos no se envían. Para activarlos se define `EVENTOS_COLA_URL`.

Cómo funciona y por qué se hizo así: [docs/eventos-serverless.md](docs/eventos-serverless.md).

## CI/CD

El pipeline está en `.github/workflows/ci-cd.yml` y corre en GitHub Actions:

| Rama | Build y tests | Imagen Docker + prueba con MySQL | ECR | SQS, Lambda y API Gateway | Deploy en Swarm | Prueba e2e |
|---|---|---|---|---|---|---|
| PR a `develop` o `main` | sí | sí | no | no | no | no |
| `develop` | sí | sí | no | no | no | no |
| `main` | sí | sí | sí | sí | sí | sí |

1. **Build y tests:** `./mvnw verify` con Java 25, para auth-service y para la Lambda. Guarda los jars y los reportes de tests como artefactos.
2. **Imagen Docker:** construye la imagen, la levanta con MySQL y revisa `/actuator/health`, el login y que no corra como root.
3. **Publicar en ECR:** con `deploy/aws-recursos.sh` crea el repositorio ECR y abre los puertos del Swarm en el security group, si es que faltan. Después sube la imagen con el hash del commit y `latest`.
4. **SQS, Lambda y API Gateway:** `serverless deploy` crea o actualiza la cola, la DLQ, la Lambda, el tema SNS y el API Gateway.
5. **Deploy en Swarm:** busca las EC2 por su nombre y entra con EC2 Instance Connect usando una llave de un solo uso. Inicia el Swarm, suma el worker si existe, despliega el stack con la imagen nueva y la URL de la cola, y comprueba que responda desde internet.
6. **Prueba e2e:** `pruebas/e2e.sh` prueba contra el API Gateway: registro, login, token y 3 logins fallidos. Después revisa en CloudWatch que la Lambda haya enviado la alerta.

En GitHub solo se guardan las tres credenciales de AWS Academy (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`). Las claves de MySQL y JWT se generan en la EC2, quedan como secretos de Swarm y no están en el código. Para dejar la EC2 y GitHub listos, sigue la guía [docs/despliegue-aws.md](docs/despliegue-aws.md).

`GET /actuator/health` es público y solo muestra el estado (`UP` o `DOWN`), sin detalles. El pipeline lo usa para saber si el deploy funcionó.

## Verificar el despliegue

Después de un deploy en `main`:

1. **El pipeline** termina con los 6 jobs en verde. El último, la prueba e2e, ya revisa todo el flujo contra producción.
2. **El servicio responde por el API Gateway:**
   ```bash
   curl https://8l9o265h7a.execute-api.us-east-1.amazonaws.com/actuator/health
   ```
   Tiene que responder `{"status":"UP"...}`.
3. **El cluster está completo.** En la EC2 manager:
   ```bash
   bash auth-service/swarm/estado.sh
   ```
   Tienen que salir 2 nodos `Ready` y `auth_auth-service` en `2/2`.
4. **Los endpoints responden bien:** en Postman, con el entorno **RutaLimpia AWS**, el registro da `201`, el email repetido `409` y el perfil sin token `401`. La ruta interna da `404`, porque el API Gateway no la publica.
5. **La alerta funciona:** después de 3 logins fallidos seguidos, en CloudWatch (`/aws/lambda/rl-auth-eventos-prod-alertas`) aparece `ALERTA enviada` y llega el correo.

Si la Lambda no procesa la cola después de reiniciar el Learner Lab, hay que volver a habilitar su disparador SQS (Lambda > Configuración > Desencadenadores).

## Cómo probarlo

### Con Swagger

Con el servicio corriendo, entrar a `http://localhost:8081/swagger-ui.html`. Para las rutas protegidas, primero hacer login, copiar el token y pegarlo en el botón **Authorize**.

### Con Postman

1. Importar los dos archivos de la carpeta `docs/postman`.
2. Elegir el environment **RutaLimpia local**, o **RutaLimpia AWS** para probar en la nube a través del API Gateway.
3. Ejecutar las requests de la carpeta **01 auth** en orden, o usar **Run collection** para correrlas todas de una vez.

Los logins guardan el token solos, así que las demás requests ya quedan listas para usarse.

En AWS no se cargan los usuarios de prueba (`SEED_DATA=never`), así que ahí se usan el registro, el login de un usuario nuevo y los casos de error. La ruta interna responde 404 porque el API Gateway no la publica.
