# 🍎 Guía de Instalación de Godot en macOS

Esta guía te ayudará a instalar Godot y ejecutarlo desde la terminal con el comando `godot`.

## ⚡ Ya tienes Godot descargado? Salta directamente a la Opción 2 (Paso 2)

Si ya descargaste Godot desde la web y lo tienes en `/Applications`, **NO necesitas descargarlo de nuevo**. Solo necesitas crear un alias para ejecutarlo desde terminal. Ve directamente al **Paso 2 de la Opción 2**.

---

## Opción 1: Homebrew (Más Fácil) ⭐

Si tienes Homebrew instalado, esta es la forma más simple:

```bash
# Instalar Godot
brew install --cask godot

# Verificar instalación
godot --version
```

¡Listo! Ahora puedes usar el comando `godot` desde cualquier terminal.

## Opción 2: Descarga Manual + Alias

### Paso 1: Descargar Godot

1. Ve a https://godotengine.org/download/macos/
2. Descarga **Godot Engine - Standard version 4.2** o superior
3. Abre el archivo `.zip` descargado
4. Arrastra `Godot.app` a tu carpeta **Applications**

### Paso 2: Crear el Alias

Abre tu terminal y ejecuta:

```bash
# Abrir el archivo de configuración de zsh
nano ~/.zshrc
```

### Paso 3: Añadir el Alias

Dentro del editor nano, añade esta línea al final del archivo:

```bash
alias godot="/Applications/Godot.app/Contents/MacOS/Godot"
```

### Paso 4: Guardar y Salir

1. Presiona `Ctrl + X` para salir
2. Presiona `Y` para confirmar los cambios
3. Presiona `Enter` para guardar

### Paso 5: Recargar la Configuración

```bash
# Recargar el archivo de configuración
source ~/.zshrc
```

### Paso 6: Verificar

```bash
# Probar el comando
godot --version

# Debería mostrar algo como: 4.2.0.stable.official
```

## Opción 3: Symlink (Alternativa al Alias)

Si prefieres un symlink en lugar de un alias:

```bash
# Crear el directorio para binarios locales si no existe
mkdir -p ~/bin

# Crear el symlink
ln -s "/Applications/Godot.app/Contents/MacOS/Godot" ~/bin/godot

# Añadir ~/bin al PATH (si no está ya)
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc

# Recargar configuración
source ~/.zshrc

# Verificar
godot --version
```

## 🚀 Ahora Puedes Usar Godot

Una vez instalado correctamente, puedes:

### Abrir el proyecto desde terminal:

```bash
cd calima-online-steam
godot project.godot
```

### Ejecutar el juego directamente (sin editor):

```bash
cd calima-online-steam
godot --headless
```

### Abrir el editor en una escena específica:

```bash
godot scenes/Main.tscn
```

## 🐛 Solución de Problemas

### Error: "zsh: command not found: godot"

**Causa**: El alias/symlink no se aplicó correctamente.

**Solución**:
```bash
# Verificar que el archivo .zshrc tiene el alias
cat ~/.zshrc | grep godot

# Si no aparece nada, vuelve al Paso 2 de la Opción 2

# Si aparece pero no funciona, recarga el terminal:
source ~/.zshrc

# O cierra y abre una nueva ventana de terminal
```

### Error: "operation not permitted"

**Causa**: macOS necesita permisos para ejecutar la aplicación.

**Solución**:
1. Abre Godot.app desde Applications (doble click)
2. macOS te pedirá confirmación de seguridad
3. Ve a **System Preferences → Security & Privacy**
4. Click en "Open Anyway"
5. Vuelve a intentar desde terminal

### Verificar la ruta de Godot

Si instalaste Godot en otra ubicación:

```bash
# Buscar dónde está Godot
find /Applications -name "Godot.app" 2>/dev/null

# Usar esa ruta en el alias
# Por ejemplo si está en /Applications/Games/Godot.app:
alias godot="/Applications/Games/Godot.app/Contents/MacOS/Godot"
```

## 🎮 Comandos Útiles de Godot

```bash
# Ver ayuda
godot --help

# Abrir el project manager
godot -p

# Ejecutar un script específico
godot -s script.gd

# Exportar el proyecto
godot --export "macOS" output.zip
```

## 📝 Notas Adicionales

- **Bash users**: Si usas bash en lugar de zsh, reemplaza `.zshrc` con `.bash_profile` o `.bashrc`
- **Versión recomendada**: Godot 4.2 o superior para este proyecto
- **Apple Silicon (M1/M2)**: Descarga la versión "macOS (universal)" que funciona en chips Apple y Intel

## ✅ Verificación Final

Para asegurarte que todo funciona:

```bash
# 1. Verificar que godot está en el PATH
which godot

# 2. Ver la versión
godot --version

# 3. Abrir el proyecto
cd calima-online-steam
godot project.godot
```

Si todos estos comandos funcionan, ¡la instalación fue exitosa! 🎉