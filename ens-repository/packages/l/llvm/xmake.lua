-- The toolchain AlexDicy/llvm-builds publishes for each platform, and, for a version no release
-- carries yet, one built from source here: a version bump has to produce the toolchain before a
-- release can hold it, so the published scheme cannot reach that version and the source scheme does.
-- Windows has no source build (a release carries LLVM's own archive for it, and xmake-repo declines
-- a Windows build), so only Linux and macOS use that path.
--
-- The source build is xmake-repo's own definition of this package, copied so the two produce the
-- same toolchain: the project, the runtimes and the flags below are what the published toolchains
-- were built with, and `package:has_tool("cxx", "clang")` decides libc++ against libstdc++ there too.
package("llvm")
    set_kind("toolchain")
    set_homepage("https://llvm.org/")
    set_description("The LLVM Compiler Infrastructure")

    -- published first, so a version a release carries is taken from it and nothing is compiled
    add_schemes("published", "source")

    local release = "https://github.com/AlexDicy/llvm-builds/releases/download/llvm-21.1.0-r2/llvm-21.1.0-"
    local toolchain = "https://github.com/AlexDicy/llvm-builds/releases/download/llvm-23.1.4-r1/llvm-23.1.4-"
    local upstream = "https://github.com/llvm/llvm-project/releases/download/llvmorg-$(version)/clang+llvm-$(version)-"
    local source_tarball = "https://github.com/llvm/llvm-project/releases/download/llvmorg-$(version)/llvm-project-$(version).src.tar.xz"

    on_source(function (package)
        local published = package:scheme("published")
        local source = package:scheme("source")

        -- what the release carries, per platform
        if is_plat("linux") then
            if is_arch("arm64", "aarch64") then
                published:add("urls", release .. "linux-arm64-llvm.tar.xz")
                published:add("versions", "21.1.0", "3ad6dd3759f088171de3f678ce072e142412f5bd15c00580b9298cfc9ac8628b")
                published:add("urls", toolchain .. "linux-arm64-llvm.tar.xz", {alias = "toolchain"})
                published:add("versions", "toolchain:23.1.4", "ad37aa23a5eebbdef17fbff9fba47c704ec7c13d47274b0e471119caf0821003")
            else
                published:add("urls", release .. "linux-x64-llvm.tar.xz")
                published:add("versions", "21.1.0", "b854d5f70450d36b3b19f05813b4ecd76b6038415853f49e78d4a4d9bc36a9c6")
                published:add("urls", toolchain .. "linux-x64-llvm.tar.xz", {alias = "toolchain"})
                published:add("versions", "toolchain:23.1.4", "abb5489fca1373f3173b37dc3c2561a0c313f35b912ba51a90e04b349bf27d75")
            end
        elseif is_plat("macosx") then
            published:add("urls", release .. "macos-arm64-llvm.tar.xz")
            published:add("versions", "21.1.0", "14bdfaec139cc73e970eade4de0d59ea586d47fa38b79df9973eb3d6ae6d4000")
            published:add("urls", toolchain .. "macos-arm64-llvm.tar.xz", {alias = "toolchain"})
            published:add("versions", "toolchain:23.1.4", "61700cb74bfdb55e5dc913ce6fc2b420aecaa0db5e1bf2f2e72a0557aee8fa6f")
        elseif is_plat("windows") then
            -- LLVM's own archive for the target, which is what a release carries repacked, so a
            -- version ahead of the release needs no asset published first
            published:add("urls", upstream .. (is_arch("arm64") and "aarch64" or "x86_64") .. "-pc-windows-msvc.tar.xz")
            if is_arch("arm64") then
                published:add("versions", "23.1.4", "f0d2e32424850ffb9b6aef190587a8298353d858a8a7260f490c173fe98d6811")
            else
                published:add("versions", "23.1.4", "854bffcfc84528e0ee92490ff5c178920abd358a79c3e98f053e41e3e8e4c6d2")
            end
        end

        -- built here, for a version the release does not carry
        source:add("urls", source_tarball)
        source:add("versions", "23.1.4", "819ecf7351f1a66f76b2d701d8942faaf5faeb324cb90c9d5b090de142434bb2")
    end)

    on_load(function (package)
        if package:current_scheme():name() == "source" then
            package:add("deps", "cmake")
            package:add("deps", "python 3.x", {kind = "binary", host = true})
            package:add("deps", "zlib", "libffi", {host = true})
            if package:is_plat("linux") then
                package:add("deps", "binutils", {host = true}) -- needed for gold and strip
            end
        end
    end)

    on_install("linux", "macosx", "bsd", function (package)
        if package:current_scheme():name() ~= "source" then
            os.cp("*", package:installdir(), {symlink = true})
            return
        end

        import("lib.detect.find_tool")
        import("package.tools.cmake")
        local configs = {
            "-DCMAKE_BUILD_TYPE=Release",
            "-DLLVM_ENABLE_PROJECTS=clang",
            "-DLLVM_ENABLE_RUNTIMES=compiler-rt;libunwind;libcxx;libcxxabi",
            "-DLLVM_POLLY_LINK_INTO_TOOLS=ON",
            "-DLLVM_BUILD_EXTERNAL_COMPILER_RT=ON",
            "-DLLVM_LINK_LLVM_DYLIB=ON",
            "-DLLVM_ENABLE_EH=ON",
            "-DLLVM_ENABLE_FFI=ON",
            "-DLLVM_ENABLE_RTTI=ON",
            "-DLLVM_INCLUDE_DOCS=OFF",
            "-DLLVM_INCLUDE_TESTS=OFF",
            "-DLLVM_INSTALL_UTILS=ON",
            "-DLLVM_ENABLE_Z3_SOLVER=OFF",
            "-DLLVM_OPTIMIZED_TABLEGEN=ON",
            "-DLLVM_TARGETS_TO_BUILD=all",
            "-DFFI_INCLUDE_DIR=" .. package:dep("libffi"):installdir("include"),
            "-DFFI_LIBRARY_DIR=" .. package:dep("libffi"):installdir("lib"),
            "-DLIBOMP_INSTALL_ALIASES=OFF"
        }
        -- LLVM_CREATE_XCODE_TOOLCHAIN requires full Xcode to detect its version, and fails when
        -- only the command line tools are installed
        local xcodebuild = package:is_plat("macosx") and find_tool("xcodebuild") or false
        table.insert(configs, "-DLLVM_CREATE_XCODE_TOOLCHAIN=" .. (xcodebuild and "ON" or "OFF"))
        table.insert(configs, "-DLLVM_BUILD_LLVM_C_DYLIB=" .. (package:is_plat("macosx") and "ON" or "OFF"))
        if package:has_tool("cxx", "clang", "clangxx") then
            table.insert(configs, "-DLLVM_ENABLE_LIBCXX=ON")
        else
            table.insert(configs, "-DLLVM_ENABLE_LIBCXX=OFF")
            table.insert(configs, "-DCLANG_DEFAULT_CXX_STDLIB=libstdc++")
            local binutils = package:dep("binutils")
            if binutils then
                table.insert(configs, "-DLLVM_BINUTILS_INCDIR=" .. binutils:installdir("include"))
            end
        end
        os.cd("llvm")
        cmake.install(package, configs)
    end)

    -- Windows takes LLVM's own archive whole: it holds the programs, the headers, the libraries and
    -- the builtins the toolchain package provides
    on_install("windows", function (package)
        os.cp("*", package:installdir(), {symlink = true})
    end)

    on_test(function (package)
        if not package:is_plat("windows") then
            os.vrun("llvm-config --version")
        end
        os.vrun("clang --version")
    end)
