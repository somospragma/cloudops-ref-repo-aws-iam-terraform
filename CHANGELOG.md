# Changelog

Todos los cambios notables en este proyecto serán documentados en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
y este proyecto adhiere a [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2026-12-04

Depende de v1.1.0 (`name_override`, `description` y `max_session_duration`).

### Añadido
- `inline_policies` (opcional) por rol: `map(string)` de nombre a documento JSON; crea `aws_iam_role_policy` con clave `<rol>/<policy>`
- `assume_role_policy_json` (opcional) por rol: trust policy completa que reemplaza a la generada
- `locals.tf`: `inline_policy_flat` e `inline_policy_map` (patrón `flatten` + `for`, como `policy_map`; una clave repetida fallaría con `Duplicate object key`)
- Validaciones: `assume_role_policy_json` debe ser JSON con la clave `Statement` y no puede combinarse con `principal_conditions` ni `identifiers` no vacíos ni con `assume_role_actions` distinto del default (el trust no descarta campos en silencio); el nombre de cada inline policy debe cumplir el patrón de IAM (sin `/`; por eso la clave `<rol>/<policy>` es única) y su documento debe ser JSON con `Statement`
- Pruebas (`tests/inline_trust.tftest.hcl`, `tests/unknown_trust/`): inline policies, trust propio, las guardas anteriores y plan con `assume_role_policy_json` desconocido hasta el apply
- README: adopción de roles existentes (import) y advertencia sobre el trust policy propio

### Compatibilidad
- Retrocompatible: los dos atributos son opcionales con default neutro (`{}` y `null`) y las validaciones nuevas solo se evalúan sobre esos campos nuevos
- El data source `assume_role` conserva `for_each = var.iam_config`, igual que en v1.0.1 (no cambian sus claves ni su comportamiento si `assume_role_policy_json` se conoce recién en el apply)
- No cambian direcciones de recursos ni claves de `for_each` existentes, variables ni outputs existentes ni las versiones requeridas de Terraform/provider

### Nota
- Las inline policies están pensadas para adoptar roles existentes; para roles nuevos se recomienda `policies` (policies gestionadas). No son exclusivas: las que el rol ya tenga y no estén en `inline_policies` no se gestionan ni se borran
- Con `assume_role_policy_json` el módulo deja de garantizar el trust policy del rol: su revisión de seguridad queda del lado del consumidor
- Quitar una entrada de `inline_policies` borra esa policy del rol en AWS; renombrar la clave del rol cambia la dirección de sus inline (usar `moved {}`). No gestiones la misma inline (mismo rol y nombre) también fuera del módulo: ambos recursos se pisarían
- La validación de `assume_role_policy_json` es estructural (JSON con la clave `Statement`); no limita quién puede asumir el rol. Si el JSON se conoce recién en el apply, las validaciones pueden ejecutarse en el apply en lugar del plan: el apply falla antes de crear el rol

---

## [1.1.0] - 2026-12-04

### Añadido
- `name_override` (opcional) por rol: nombre físico exacto del `aws_iam_role`
- `description` (opcional) por rol
- `max_session_duration` (opcional) por rol, validado como número entero entre 3600 y 43200 segundos
- `locals.tf`: `role_names`
- Pruebas con `terraform test` y `mock_provider` en `tests/` (retrocompatibilidad, incluido el contenido del trust policy, y funcionalidad nueva)
- `sample/iam`: variable `profile` (faltaba su declaración y `providers.tf` la usaba) y ejemplo de adopción de un rol existente

### Cambiado
- `main.tf`: el nombre del rol y el tag `Name` se toman de `local.role_names`

### Compatibilidad
- Retrocompatible: todos los atributos nuevos son opcionales con default neutro (`null`)
- Sin `name_override` el nombre físico es idéntico al de v1.0.1; pasar `null` en `description` y `max_session_duration` equivale a omitir el atributo, igual que en v1.0.1, así que el plan no cambia respecto de v1.0.1
- No cambian direcciones de recursos ni claves de `for_each` existentes (`iam_role`, `assume_role`, `policy`, `attachment`, `managed_policy_attachment`)
- No cambian variables ni outputs existentes ni las versiones requeridas de Terraform/provider

---

## [1.0.1] - 2026-06-04

### Añadido
- Soporte para múltiples políticas por rol (`policies` como lista) para evitar el límite de 6144 caracteres de AWS IAM Policy
- `locals.tf` con patrón flatten: genera una entrada por cada policy (`policy_flat` + `policy_map`)
- Fix en `sample/iam/data.tf`: `aws_caller_identity` ahora usa `provider = aws.alias01`

### Cambiado
- `main.tf`: recursos `aws_iam_policy` y `aws_iam_role_policy_attachment` iteran sobre `local.policy_map`
- Nomenclatura de policies incluye `policy_idx` para unicidad entre múltiples policies del mismo rol
- `terraform.tfvars.sample` actualizado con 3 ejemplos: una policy, múltiples policies, managed policies

### Nota
- Para múltiples policies, definir cada una como un objeto en la lista `policies`
- El campo `assume_role_actions` por defecto es `["sts:AssumeRole"]`; para EKS Auto Mode usar `["sts:AssumeRole", "sts:TagSession"]`

---

## [1.0.0] - 2023-09-20

### Añadido
- Versión inicial del módulo IAM
- Soporte para roles y políticas IAM con `iam_config` como `map(object())`
- Soporte para políticas administradas de AWS (`managed_policy_arns`)
- Campo `assume_role_actions` para personalizar acciones del assume role policy
- Campo `additional_tags` para tags específicos por rol
- Validaciones en `variables.tf` para campos obligatorios y tipos de principal
- Configuración de providers con alias (`aws.project`)
- Sample completo en `sample/iam/` con ejemplos funcionales
