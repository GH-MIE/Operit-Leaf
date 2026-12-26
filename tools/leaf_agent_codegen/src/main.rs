use operit_proxy_scan::{scan_core_proxy, CoreProxyScanConfig};

fn main() {
    let root = std::env::current_dir().expect("repository root");
    std::env::set_var("CARGO_CFG_TARGET_ARCH", std::env::consts::ARCH);
    let output = scan_core_proxy(CoreProxyScanConfig::from_proxy_manifest_dir(
        root.join("core/crates/proxy/local"),
    ));
    operit_proxy_dart_codegen::write_dart_proxy_artifacts(
        &output.proxy_manifest_dir,
        &output.objects,
        &output.serializable_type_definitions,
    );
    operit_plugin_sdk_codegen::generate_plugin_sdk_client_bindings(
        &output.objects,
        &output.serializable_type_definitions,
        &root.join("plugins/sdk/clients"),
    ).expect("generate plugin SDK clients");
}
