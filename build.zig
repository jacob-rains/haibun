const std = @import("std");

// Although this function looks imperative, note that its job is to
// declaratively construct a build graph that will be executed by an external
// runner.
pub fn build(build_obj: *std.Build) void {
    // Standard target options allows the person running `zig build` to choose
    // what target to build for. Here we do not override the defaults, which
    // means any target is allowed, and the default is native. Other options
    // for restricting supported target set are available.
    const target = build_obj.standardTargetOptions(.{});

    // Standard optimization options allow the person running `zig build` to
    // select between Debug, ReleaseSafe, ReleaseFast, and ReleaseSmall.
    // Here we do not set a preferred release mode, allowing the user to
    // decide how to optimize.
    const optimize = build_obj.standardOptimizeOption(.{
        .preferred_optimize_mode = .Debug,
    });

    const regex = build_obj.dependency("regex", .{
        .target = target,
        .optimize = optimize,
    });

    // This creates a "module", which represents a collection of source files
    // alongside some compilation options, such as optimization mode and
    // linked system libraries. Every executable or library we compile
    // will be based on one or more modules.
    const lib_mod = build_obj.createModule(.{
        // `root_source_file` is the Zig "entry point" of the module. If a module
        // only contains e.g. external object files, you can make this `null`.
        // In this case the main source file is merely a path, however, in more
        // complicated build scripts, this could be a generated file.
        .root_source_file = build_obj.path("src/haibun.zig"),
        .target = target,
        .optimize = optimize,
    });

    // We will also create a module for our other entry point, 'main.zig'.
    const exe_mod = build_obj.createModule(.{
        // `root_source_file` is the Zig "entry point" of the module. If a module
        // only contains e.g. external object files, you can make this `null`.
        // In this case the main source file is merely a path, however, in more
        // complicated build scripts, this could be a generated file.
        .root_source_file = build_obj.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    // Modules can depend on one another using the `std.Build.Module.addImport`
    // function. This is what allows Zig source code to use `@import("foo")`
    // where 'foo' is not a file path. In this case, we set up `exe_mod` to
    // import `lib_mod`.
    exe_mod.addImport("haibun", lib_mod);
    exe_mod.addImport("regex", regex.module("regex"));
    lib_mod.addImport("regex", regex.module("regex"));

    // Now, we will create a static library based on the module we created above.
    // This creates a `std.Build.Step.Compile`, which is the build step
    // responsible for actually invoking the compiler.
    const lib = build_obj.addLibrary(.{
        .linkage = .dynamic,
        .name = "haibun",
        .root_module = lib_mod,
    });

    // This declares intent for the library to be installed into the standard
    // location when the user invokes the "install" step (the default step when
    // running `zig build`).
    build_obj.installArtifact(lib);

    // This creates another `std.Build.Step.Compile`, but this one builds an
    // executable rather than a static library.
    const exe = build_obj.addExecutable(.{
        .name = "haibun",
        .root_module = exe_mod,
    });

    // This declares intent for the executable to be installed into the
    // standard location when the user invokes the "install" step (the default
    // step when running `zig build`).
    build_obj.installArtifact(exe);

    // This *creates* a Run step in the build graph, to be executed when another
    // step is evaluated that depends on it. The next line below will establish
    // such a dependency.
    const run_cmd = build_obj.addRunArtifact(exe);

    // By making the run step depend on the install step, it will be run from
    // the installation directory rather than directly from within the cache
    // directory. This is not necessary, however, if the application depends on
    // other installed files, this ensures they will be present and in the
    // expected location.
    run_cmd.step.dependOn(build_obj.getInstallStep());

    // This allows the user to pass arguments to the application in the build
    // command itself, like this: `zig build run -- arg1 arg2 etc`
    if (build_obj.args) |args| {
        run_cmd.addArgs(args);
    }

    // This creates a build step. It will be visible in the `zig build --help`
    // menu, and can be selected like this: `zig build run`
    // This will evaluate the `run` step rather than the default,
    // which is "install".
    const run_step = build_obj.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);

    // Creates a step for unit testing. This only builds the test executable
    // but does not run it.
    const lib_unit_tests = build_obj.addTest(.{
        .root_module = lib_mod,
    });

    const run_lib_unit_tests = build_obj.addRunArtifact(lib_unit_tests);

    // const exe_unit_tests = build_obj.addTest(.{
    //     .root_module = exe_mod,
    // });
    //
    // const run_exe_unit_tests = build_obj.addRunArtifact(exe_unit_tests);

    // Similar to creating the run step earlier, this exposes a `test` step to
    // the `zig build --help` menu, providing a way for the user to request
    // running the unit tests.
    const test_step = build_obj.step("test", "Run unit tests");
    test_step.dependOn(&run_lib_unit_tests.step);
    // test_step.dependOn(&run_exe_unit_tests.step);
}
