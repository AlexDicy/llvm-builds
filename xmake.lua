-- Builds the LLVM packages Ens links against, with the configuration Ens uses, so the results drop
-- into its package cache unchanged. The requires below are copied from Ens's xmake.lua
-- (main @ 95625f24) and ens-repository/ is a copy of its scripts/repository, where libllvm's build
-- lives. When Ens changes either, change them here too.

add_rules("mode.release")
add_repositories("ens ens-repository")

-- the versions this run builds, from the workflow's inputs: the toolchain moves ahead of the
-- libraries, so one run can carry a newer compiler than the libraries ens links, and each package is
-- built at whichever version the run asks for
local llvm_version = os.getenv("LLVM_VERSION") or "21.1.0"
local libllvm_version = os.getenv("LIBLLVM_VERSION") or "21.1.0"

-- PACKAGE names the one package a run builds ("llvm" or "libllvm"); unset builds both. Only the
-- requested package is declared, since `xmake require` installs every declared requirement and a
-- toolchain run must not also compile the libraries.
local only = os.getenv("PACKAGE")
local wanted = {}
if only ~= "libllvm" then
    add_requires("llvm " .. llvm_version)
    table.insert(wanted, "llvm")
end
if only ~= "llvm" then
    add_requires("libllvm " .. libllvm_version, { configs = { lld = true, clang = false, target_x86 = true, target_aarch64 = true,
                                                 cxflags = is_plat("macosx") and "--target=arm64-apple-macos15.0" or nil } })
    table.insert(wanted, "libllvm")
end

target("packages")
    set_kind("phony")
    add_packages(table.unpack(wanted))
