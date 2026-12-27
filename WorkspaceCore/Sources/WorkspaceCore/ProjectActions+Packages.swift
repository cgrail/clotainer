import Foundation

extension ProjectActions {
    /// `true` after an install of npm, pnpm, Yarn or Bun on this system. Yarn can write `.pnp.cjs` in place of `node_modules`.
    static func hasPackages(in path: String, macOS: Bool) -> Bool {
        let names = names(in: path)
        if names.contains(".pnp.cjs") { return true }
        return names.contains("node_modules") && !isForOtherSystem(path + "/node_modules", macOS: macOS)
    }

    /// `true` when an install on the other system made the packages, for example before a switch from the Mac to a container.
    /// Packages with programs, like esbuild, have one package for each system, like `@esbuild/darwin-arm64`.
    /// The install adds only the one of its own system.
    /// shortcut: does not find programs that the install compiled itself, add a check of their files if projects need it.
    private static func isForOtherSystem(_ modules: String, macOS: Bool) -> Bool {
        let top = names(in: modules)
        // pnpm keeps the packages in `.pnpm`, with names like `@esbuild+darwin-arm64@0.25.0`.
        let packages = top + top.filter { $0.hasPrefix("@") || $0 == ".pnpm" }.flatMap { names(in: modules + "/" + $0) }
        let has = { (system: String) in packages.contains { $0.contains(system + "-arm64") || $0.contains(system + "-x64") } }
        return macOS ? has("linux") && !has("darwin") : has("darwin") && !has("linux")
    }

    private static func names(in path: String) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
    }
}
