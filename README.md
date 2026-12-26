# zhyTyMods

Into the Breach 的 Mod 合集（by zhyTy）。整个文件夹是一个 ITB ModLoader 可识别的合集包，既支持整包安装，也支持把其中任意一个子 mod 单独拷出来使用。

## 一、包设计结构

本合集采用「**总包 → 分类目录 → 子 mod**」三级结构。游戏内 **Mod Content（模组配置）** 菜单中，总包下会显示可展开/收起的分类分组。

| 分类目录 | 游戏内分组 | 分类 id | 放置内容 |
|---|---|---|---|
| `mods/weapons/` | 武器 / Weapons | `zhyty_cat_weapons` | 独立的武器子 mod |
| `mods/enemies/` | 敌方单位 / Enemy Units | `zhyty_cat_enemies` | 独立的敌人 / Boss 子 mod |
| `mods/pilots/` | 驾驶员 / Pilots | `zhyty_cat_pilots` | 独立的驾驶员 / 驾驶员技能子 mod |
| `mods/squads/` | 机甲战队 / Mech Squads | `zhyty_cat_squads` | 完整的小队子 mod（小队自带的专属机甲、武器、敌人放在同一子 mod 内，不拆散） |
| `mods/misc/` | 其他 / Misc | `zhyty_cat_misc` | 跨类别综合功能、机制改动或不易归类的子 mod |

目录结构约定：

```text
zhyTyMods/
├─ scripts/
│  └─ init.lua                  总包入口（submodFolders = { "mods/" }）
├─ img/
│  └─ icon.png                  总包图标
└─ mods/
   └─ <分类目录>/
      ├─ scripts/init.lua       分类分组壳（只声明分组信息，不写游戏逻辑）
      ├─ img/icon.png           分组图标
      └─ mods/
         └─ <子Mod目录>/
            ├─ scripts/         子 mod 入口 init.lua 及其 Lua 代码
            └─ img/             子 mod 贴图、图标等资源
```

规则说明：
- `mods/` 根目录下只放上述 5 个固定分类目录，具体子 mod 一律放在 `mods/<分类>/mods/<子Mod目录>/` 下，中间的 `mods/` 层不能省略。
- 分类目录的 `mods/` 为空时，用 `.gitkeep` 保留空目录供 Git 跟踪；ModLoader 只会扫描子目录，会忽略 `.gitkeep`。

## 二、安装方法

前置要求：已安装 [ITB ModLoader](https://github.com/itb-community/ITB-ModLoader)（需要 `modApiVersion >= 2.9.7`）。本合集不强制依赖第三方 mod 或汉化补丁。

支持以下两种安装方式，**二选一，不要混装**：

### 方式 A：整包安装（推荐）

适合想要分类菜单、一次安装合集内全部子 mod 的玩家。

1. 推荐从 GitHub 仓库的 **Releases** 页面下载自动打包好的 `zhyTyMods-*.zip`（解压后第一层就是 `zhyTyMods/`，只含游玩必需内容）；也可点仓库页 **Code → Download ZIP** 获取源码包。
2. 解压后，将整个 `zhyTyMods` 文件夹放到 `<Into The Breach>/mods/` 下，确保 `<Into The Breach>/mods/zhyTyMods/scripts/init.lua` 存在（若下载的是 Code → Download ZIP，外层文件夹名可能是 `仓库名-main`，同样直接放进 `mods/` 即可，不要多套一层目录）。
3. 启动游戏，进入主菜单 **Mod Content**：
   - 展开「zhyTy 的 Mod 合集」即可看到各分类分组。
   - 分类前的勾选框为三态框，可一键开启/关闭该分类下所有子 mod；也可以单独勾选某个子 mod，ModLoader 会自动启用它的上级分类和总包。

### 方式 B：只安装某一个子 mod

适合只想要某一个功能、不想装整个合集的玩家。

1. 从 `mods/<分类>/mods/` 下找到目标子 mod 文件夹。
2. **只拷贝这一层子 mod 文件夹本身**，直接放到 `<Into The Breach>/mods/` 下，即：
   `<Into The Breach>/mods/<子Mod目录>/scripts/init.lua`
3. 启动游戏，在 **Mod Content** 中直接勾选该子 mod 即可（此时没有外层合集和分类分组壳）。

## 三、注意事项

1. **禁止合集版与单独版混装**：两者的子 mod `id` 相同，同时放进游戏 `mods/` 目录会导致 ModLoader 因重复 `id` 拒绝挂载。装了整包合集就直接在合集分组里勾选，不要再单独拷一份子 mod 到 `mods/` 下。
2. **子 mod 自包含约定**：所有子 mod 均使用自身路径定位脚本与贴图，`dependencies` 保持为空 `{}`（放在合集内时 ModLoader 会自动注入上级依赖）。第三方增强接口（如 `modapiext`）只作可选增强，缺失时自动退回基础逻辑，不影响运行。
3. **日志与排错**：若子 mod 未生效或报错，先检查是否同时存在两份同 id 的子 mod，并查看游戏目录下的 `modloader.log` 与 `error.txt`。
4. **开发文件不随仓库发布**：`docs/`、`tools/` 以及未使用的备用素材目录已在 `.gitignore` 中忽略。从 GitHub 下载的源码即为干净的游玩包；若从本地文件夹手动打 zip，请排除这些开发目录。

## 许可

代码可自由参考学习；使用的原版贴图/图标版权归 Subset Games 所有。
