//! Rust bootstrap library host. The source compiler remains rooted at src/lib.lkj.
#[path = "runtime.rs"]
pub mod bootstrap_runtime;
mod debug;
#[path = "output.rs"]
pub mod host;
include!(concat!(env!("OUT_DIR"), "/source-json-module.rs"));
include!(concat!(env!("OUT_DIR"), "/language-module.rs"));

pub(crate) use language::facts;
pub use language::{
    ast, authority, child_image, entry_grants, backend, check, diagnostic, diagnostics, elaborate, frontend, partial_check, generics, ir, ir_text, ir_binary, json,
    names, native, optimizer, resolve, reuse, runtime_memory, runtime_diagnostics, sha256, source, syntax,
    meaning, semantic, semantic_facts, structure_edit, structure_write, structure_replay, structure_refactor,
};

/// Rust witness provisioning for the pure compiler.
pub mod compiler {
    use crate::ast::{Diagnostic, Span};
    pub use crate::language::compiler::{check_bundle, check_source};
    use crate::source::SourceBundle;
    pub fn compile(bundle: &SourceBundle) -> Result<Vec<u8>, Diagnostic> {
        let runtime = crate::bootstrap_runtime::get().map_err(|message| {
            let mut problem = Diagnostic::new(Span::default(), "E_RUNTIME", &message);
            problem.path = bundle.root.clone();
            problem
        })?;
        crate::language::compiler::compile(bundle, runtime)
    }
    pub fn compile_with_runtime(
        bundle: &SourceBundle,
        runtime: &crate::runtime::Runtime,
    ) -> Result<Vec<u8>, Diagnostic> {
        crate::language::compiler::compile(bundle, runtime)
    }
}

pub use language::interpreter;

/// Preserve the driver's access to the crate-local integer formatter.
pub fn wide_integer_text(low: u64, high: u64, signed: bool) -> String {
    interpreter::wide_integer_text(low, high, signed)
}

/// Rust bootstrap preparation of the declared runtime source.
/// The backend itself only seals already checked IR.
pub mod runtime {
    pub use crate::language::runtime::*;
    pub use crate::language::runtime_memory::{Memory, MemoryFault};
    pub fn prepare(
        bundle: &crate::source::SourceBundle,
    ) -> Result<Runtime, crate::ast::Diagnostic> {
        seal(crate::compiler::check_bundle(bundle)?)
    }
}

pub use language::x86;

/// The source library trims bytes 9 through 13 and 32, including vertical tab.
pub fn trim_source_ascii(value: &str) -> &str {
    let bytes = value.as_bytes();
    let mut start = 0usize;
    let mut end = bytes.len();
    while start < end {
        let byte = bytes[start];
        if byte != 32u8 && (byte < 9u8 || byte > 13u8) { break; }
        start += 1usize;
    }
    while end > start {
        let byte = bytes[end - 1usize];
        if byte != 32u8 && (byte < 9u8 || byte > 13u8) { break; }
        end -= 1usize;
    }
    &value[start..end]
}

/// Bridge a crate-local source helper across the witness's library/binary split.
pub fn structural_error(identity: &str, rule: &str, detail: &str) -> String {
    language::structure_edit::error(identity, rule, detail)
}

/// Bridge macro-provider validation across the witness's library/binary split.
pub fn macro_provider_name(name: &str) -> bool {
    syntax::macro_provider_name(name)
}

/// Bridge semantic identifier normalization across the witness's library/binary split.
pub fn identifier_name(spelling: &str) -> &str {
    syntax::identifier_name(spelling)
}

/// Bridge provider input validation across the library/binary split.
pub fn validate_macro_provider_inputs(providers: &[ast::macros::MacroProviderInput]) -> Result<(), String> {
    source::validate_macro_provider_inputs(providers)
}

/// Bridge selected generated-source option validation across the same split.
pub fn generated_source_path(path: &str) -> bool { source::generated_source_path(path) }
pub fn generated_environment_name(name: &str) -> bool { source::generated_environment_name(name) }

/// Bridge source loading with explicit macro providers across the same split.
pub fn load_report_with_providers<F: FnMut(&str) -> Result<Option<Vec<u8>>, String>>(
    root: &str,
    standard: Option<&str>,
    providers: &[ast::macros::MacroProviderInput],
    configuration: ast::BuildConfiguration,
    read: &mut F,
) -> source::SourceReport {
    source::load_report_with_providers(root, standard, providers, configuration, read)
}

/// Bridge the authored-file parser callback without moving store authority into
/// the pure compiler library.
pub fn load_report_with_parser<F: FnMut(&str) -> Result<Option<Vec<u8>>, String>,
    P: FnMut(&mut ast::Program, &str, ast::FileId, ast::ModuleId) -> syntax::ParseReport>(
    root: &str,
    standard: Option<&str>,
    providers: &[ast::macros::MacroProviderInput],
    configuration: ast::BuildConfiguration,
    read: &mut F,
    parse: &mut P,
) -> source::SourceReport {
    source::load_report_with_parser(root, standard, providers, configuration, read, parse)
}

pub mod parse_cache_bridge {
    use crate::{ast, syntax};
    pub struct Stamp(syntax::parse_cache::Stamp);
    impl Stamp {
        pub fn new(program: &ast::Program) -> Self { Self(syntax::parse_cache::Stamp::new(program)) }
    }
    pub fn key_input(program: &ast::Program, text: &str, file: ast::FileId, scope: ast::ModuleId,
        stamp: &Stamp) -> Option<Vec<u8>> {
        syntax::parse_cache::key_input(program, text, file, scope, &stamp.0)
    }
    pub fn encode(program: &ast::Program, stamp: &Stamp, report: &syntax::ParseReport) -> Option<Vec<u8>> {
        syntax::parse_cache::encode(program, &stamp.0, report)
    }
    pub fn restore(program: &mut ast::Program, stamp: &Stamp, data: &[u8]) -> Option<syntax::ParseReport> {
        syntax::parse_cache::restore(program, &stamp.0, data)
    }
    pub fn resolution_input(program: &ast::Program, stamp: &Stamp, report: &syntax::ParseReport,
        text: &str, file: ast::FileId, scope: ast::ModuleId) -> Option<Vec<u8>> {
        syntax::parse_cache::resolution_input(program, &stamp.0, report, text, file, scope)
    }
    pub fn encode_resolution(before: &ast::Program, after: &ast::Program) -> Option<Vec<u8>> {
        syntax::parse_cache::encode_resolution(before, after)
    }
    pub fn restore_resolution(program: &mut ast::Program, data: &[u8]) -> Option<()> {
        syntax::parse_cache::restore_resolution(program, data)
    }
}

/// Bridge the producer's lexical binding step across the witness crate split.
pub fn bind_lexical_scopes(program: &mut ast::Program) {
    resolve::bind_lexical_scopes(program)
}

/// Preserve source-crate access to the retained-body detector in the binary.
pub fn retained_body_failure(source: &source::SourceReport, problems: &[ast::Diagnostic]) -> bool {
    partial_check::retained_body_failure(source, problems)
}

/// Bridge unit elaboration with the selected physical source paths.
pub fn infer_resolved_report_with_source_paths<'source>(
    source: &'source ast::Program,
    all_library: bool,
    capture_references: bool,
    paths: &[String],
) -> Result<elaborate::TypedDefinitions<'source>, Vec<ast::Diagnostic>> {
    elaborate::infer_resolved_report_with_source_paths(source, all_library, capture_references, paths)
}

/// Preserve source-crate access across the optional witness crate split.
pub fn proof_domain(producer: &[u8], secret: &[u8]) -> reuse::ProofDomain {
    reuse::ProofDomain::new(producer, secret)
}

/// Preserve the native source-location table helper at the witness boundary.
pub fn native_messages(program: &ir::Program) -> Vec<String> {
    native::messages(program)
}

/// Preserve the command-record type across the witness's library/binary split.
pub mod command_records {
    pub use crate::language::native::records::Store;
}

/// Preserve the crate-local envelope-header helper at the witness boundary.
pub fn seal_header(
    producer: &[u8], secret: &[u8], namespace: &str, key: &str, length: usize, digest: &[u8],
) -> Vec<u8> {
    reuse::seal_header(producer, secret, namespace, key, length, digest)
}
