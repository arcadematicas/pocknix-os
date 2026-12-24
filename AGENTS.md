# AGENTS.md — pocknix-os (rama de trabajo `odin3-sm8750`)

Árbol de compilación del sistema. El contexto del proyecto está en
`../pocknix-odin3-support/AGENTS.md` y el estado en `../pocknix-odin3-support/docs/MEMORY/`.

## Reglas de build

- `DEVICE=sm8750` obligatorio; el kernel se compila aquí (`sudo make kernel`) y los paquetes con
  `sudo make packages PKG=...` (sudo pide contraseña; `PC_SUDO` en `~/.config/calvos-secrets.env`).
- La rama de trabajo actual es `odin3-sm8750` (la rama del proyecto; la temporal `gamescope-3.17` se consolidó en ella y se borró, `lepton` queda como predecessor); `origin` es `shuuri-labs/pocknix-os` (solo fetch) y el
  push va a `arcadematicas/pocknix-os`.
- No rebasar/mergear upstream sin leer `../pocknix-odin3-support/AGENTS.md` (modelo de ramas).
- Parches de kernel en `kernel/sm8750/patches/`; BSP/UCM en
  `devices/sm8750/packages/pocknix-bsp-sm8750/`.
- Verificar mtime/tamaño del paquete en `build/localrepo/sm8750/` antes de instalar.
- Token: no recorrer `build/`; usar `rg`/`git log -1`; no repetir versiones si el STATE las tiene.
