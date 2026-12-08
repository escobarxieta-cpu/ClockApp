# Proyecto original y compilación

Este repositorio parte de [pitt500/ClockApp](https://github.com/pitt500/ClockApp). El código original y su autoría pertenecen a sus respectivos autores. El cambio de esta copia es el workflow `.github/workflows/ios-unsigned-ipa.yml`, que construye el proyecto en GitHub Actions y empaqueta el resultado como `ClockApp-unsigned.ipa`.

El IPA se compila sin firma de código. Es un artefacto de compilación para desarrollo; por sí solo no se puede instalar en un iPhone. Para instalarlo hace falta firmarlo con un certificado y perfil de aprovisionamiento válidos.
