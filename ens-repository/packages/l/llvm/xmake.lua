-- The toolchain comes from AlexDicy/llvm-builds, which builds LLVM with the configuration this
-- tree asks for and publishes it per platform, so the compiler and the libraries ens links come
-- from one build everywhere. xmake cannot change an external package's download, so this replaces
-- xmake-repo's llvm package with one that only downloads: no source build, no components.
package("llvm")
    set_kind("toolchain")
    set_homepage("https://llvm.org/")
    set_description("The LLVM Compiler Infrastructure")

    local release = "https://github.com/AlexDicy/llvm-builds/releases/download/llvm-21.1.0-r2/llvm-21.1.0-"
    if is_plat("linux") then
        if is_arch("arm64", "aarch64") then
            add_urls(release .. "linux-arm64-llvm.tar.xz")
            add_versions("21.1.0", "3ad6dd3759f088171de3f678ce072e142412f5bd15c00580b9298cfc9ac8628b")
        else
            add_urls(release .. "linux-x64-llvm.tar.xz")
            add_versions("21.1.0", "b854d5f70450d36b3b19f05813b4ecd76b6038415853f49e78d4a4d9bc36a9c6")
        end
    elseif is_plat("macosx") then
        add_urls(release .. "macos-arm64-llvm.tar.xz")
        add_versions("21.1.0", "14bdfaec139cc73e970eade4de0d59ea586d47fa38b79df9973eb3d6ae6d4000")
    elseif is_plat("windows") then
        -- Windows takes LLVM's own archive for the target, which is what a release here carries
        -- repacked, so a version ahead of the release is taken straight from LLVM and no asset has
        -- to be published first. The release URL stays, so the versions it carries still resolve.
        local upstream = "https://github.com/llvm/llvm-project/releases/download/llvmorg-$(version)/clang+llvm-$(version)-"
        if is_arch("arm64") then
            add_urls(upstream .. "aarch64-pc-windows-msvc.tar.xz", {alias = "llvm"})
            add_urls(release .. "windows-arm64-llvm.tar.xz", {alias = "published"})
            add_versions("published:21.1.0", "d2c0437e58304f40fa67c1d17ce556c524aa68503e4c3074b6f234e2ebc5c8b7")
            add_versions("llvm:23.1.4", "f0d2e32424850ffb9b6aef190587a8298353d858a8a7260f490c173fe98d6811")
        else
            add_urls(upstream .. "x86_64-pc-windows-msvc.tar.xz", {alias = "llvm"})
            add_urls(release .. "windows-x64-llvm.tar.xz", {alias = "published"})
            add_versions("published:21.1.0", "191b345596f426126f670ba87dd971a7ded982e749aa15dbf7496f704edbca76")
            add_versions("llvm:23.1.4", "854bffcfc84528e0ee92490ff5c178920abd358a79c3e98f053e41e3e8e4c6d2")
        end
    end

    on_install(function (package)
        os.cp("*", package:installdir(), {symlink = true})
    end)

    on_test(function (package)
        if not package:is_plat("windows") then
            os.vrun("llvm-config --version")
        end
        os.vrun("clang --version")
    end)
