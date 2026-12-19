## B Music

轻量音乐播放器

## 构建

```bash
pip install fonttools
```

### For VS2022

```bash
cmake -S . -B build -G "Visual Studio 17 2022" -A x64
cmake --build build --config Release
cmake --build build --config MinSizeRel
```

### For VS2026

```bash
cmake -S . -B build -G "Visual Studio 18 2026" -A x64
cmake --build build --config Release
cmake --build build --config MinSizeRel
```

### For iOS / iPadOS

需要 Xcode 16 与 CMake 3.25+。打开 `ios/BMusic.xcodeproj` 直接运行即可，C++ 内核由 `BMusicKit` 目标自动用 CMake 构建。安装到真机时，新建 `ios/Support/Signing.local.xcconfig`，写一行 `DEVELOPMENT_TEAM = 你的 Team ID`，并换成自己的 Bundle Identifier。
