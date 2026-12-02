# AGENTS.md — pocknix-os (rama de trabajo `lepton`)

Árbol de compilación del sistema. El contexto del proyecto está en
`../pocknix-odin3-support/AGENTS.md` y el estado en `../pocknix-odin3-support/docs/MEMORY/`.

## Reglas de build

- `DEVICE=sm8750` obligatorio; el kernel se compila aquí (`sudo make kernel`) y los paquetes con
  `sudo make packages PKG=...` (sudo pide contraseña; `PC_SUDO` en `~/.config/calvos-secrets.env`).
- La rama de trabajo actual es `lepton`; `origin` es `shuuri-labs/pocknix-os` (solo fetch) y el
  push va a `arcadematicas/pocknix-os`.
- No rebasar/mergear upstream sin leer `../pocknix-odin3-support/AGENTS.md` (modelo de ramas).
- Parches de kernel en `kernel/sm8750/patches/`; BSP/UCM en
  `devices/sm8750/packages/pocknix-bsp-sm8750/`.
- Verificar mtime/tamaño del paquete en `build/localrepo/sm8750/` antes de instalar.
- Token: no recorrer `build/`; usar `rg`/`git log -1`; no repetir versiones si el STATE las tiene.
