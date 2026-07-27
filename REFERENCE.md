# Jac Hackathon Reference Map

All 58 jaseci-labs repos cloned into `reference/`. Curated guide for full-stack web app development with Jac.

## 🔴 Tier 1 — Start Here (Install + Learn)

| Repo | What | Key Files |
|------|------|-----------|
| **[jac](reference/jac/)** | The Jac language compiler & toolchain | `jac.toml`, `docs/` |
| **[this_is_jac](reference/this_is_jac/)** | Tech demo: guestbook, graph walkers, LLM calls, npm+PyPI interop, wasm | Full working app |
| **[jaseci_tutorial_code](reference/jaseci_tutorial_code/)** | Official tutorial code | Tutorial walkthroughs |
| **[the-jac-workshop](reference/the-jac-workshop/)** | Hands-on workshop | Workshop steps |
| **[jaseci_bible](reference/jaseci_bible/)** | The "bible" — language design & theory | LaTeX docs |

### Quick Start
```bash
export PATH="$HOME/.local/bin:$PATH"
jac --version          # verify install
jac create myapp       # create new project
cd reference/this_is_jac && jac start  # run demo app
```

## 🔴 Tier 2 — Build Full-Stack Web Apps

| Repo | What | Use For |
|------|------|---------|
| **[littleX](reference/littleX/)** | Minimal social media platform (Jac full-stack) | Reference architecture for any social/community app |
| **[jaseci-blogs](reference/jaseci-blogs/)** | Blog platform built in Jac | Reference for content-driven apps |
| **[jasketch](reference/jasketch/)** | Web-based sketching/diagramming tool (PNG/SVG/PDF export) | Reference for canvas/drawing apps |
| **[jaseci-studio](reference/jaseci-studio/)** | Developer workbench for building/testing Jac apps | IDE-like tooling |
| **[jac_playground](reference/jac_playground/)** | Browser-based Jac playground | Interactive learning |
| **[jac-client-examples](reference/jac-client-examples/)** | Ready-to-use client examples | Starter templates for your app |
| **[jac-client-templates](reference/jac-client-templates/)** | Client project templates | Project scaffolding |
| **[jac-client-playground](reference/jac-client-playground/)** | Client playground | Experiment with client code |

## 🟡 Tier 3 — UI Components & Styling

| Repo | What | Use For |
|------|------|---------|
| **[jaseci-webkit](reference/jaseci-webkit/)** | Web Component Library for Jaseci | Reusable UI components |
| **[jac-shadcn](reference/jac-shadcn/)** | shadcn/ui integration for Jac | Professional UI blocks (hero, pricing, dashboard, auth, etc.) |
| **[jaseci-website](reference/jaseci-website/)** | Official Jaseci website source | Reference for marketing/landing pages |
| **[jac_site](reference/jac_site/)** | jaclang.org website | Language docs site reference |

## 🟡 Tier 4 — AI & Agent Features

| Repo | What | Use For |
|------|------|---------|
| **[Agentic-AI](reference/Agentic-AI/)** | Agentic AI framework (Python) | Multi-agent systems, tool-using agents |
| **[agentic-ai-tutorial](reference/agentic-ai-tutorial/)** | Agentic AI tutorials in Jac | Learn to build AI agents |
| **[jac-mcp-playground](reference/jac-mcp-playground/)** | MCP (Model Context Protocol) integration | Connect your app to MCP servers |
| **[mtllm-evaluation](reference/mtllm-evaluation/)** | Evaluation of MTLLM (DSPy, LMQL, Jac) | Understand Jac's LLM features |
| **[mcp-inspector-lite](reference/mcp-inspector-lite/)** | Lightweight MCP inspector | Debug MCP connections |
| **[Jac-Model-Studio](reference/Jac-Model-Studio/)** | ML Studio for fine-tuning models to write Jac | Advanced AI integration |
| **[PromptCompEval](reference/PromptCompEval/)** | Prompt compilation evaluation | Prompt engineering benchmarks |

## 🟢 Tier 5 — Developer Tooling

| Repo | What | Use For |
|------|------|---------|
| **[jac-vscode](reference/jac-vscode/)** | VS Code extension for Jac | IDE support |
| **[jac-vim](reference/jac-vim/)** | Vim plugin for Jac | Vim/Neovim support |
| **[jacpacks](reference/jacpacks/)** | Jac package registry | Find community packages |
| **[jac-pre-commit](reference/jac-pre-commit/)** | Pre-commit hooks for Jac | Code quality gates |
| **[highlightjs-jac](reference/highlightjs-jac/)** | Syntax highlighting for Jac | Display Jac code on web |
| **[tree-sitter-jac](reference/tree-sitter-jac/)** | Tree-sitter grammar for Jac | AST-level editor support |
| **[jaclang-jupyter](reference/jaclang-jupyter/)** | Jupyter kernel for Jac | Notebook-style development |

## 🟢 Tier 6 — Cloud & Deployment

| Repo | What | Use For |
|------|------|---------|
| **[jac-cloud](reference/jac-cloud/)** | Cloud deployment (archived but reference) | Deployment patterns |
| **[jaseci-tilt](reference/jaseci-tilt/)** | Tilt dev environment | Local Kubernetes dev |
| **[jac-orc-manifests](reference/jac-orc-manifests/)** | Orchestration manifests | K8s deployment configs |
| **[homebrew-jac](reference/homebrew-jac/)** | Homebrew tap for jac | macOS package install |

## ⚪ Tier 7 — Misc/Reference

| Repo | What |
|------|------|
| **slam** | SLAM-related project |
| **llvm-slice** | LLVM release repackaging for Jac |
| **perfect** | Example project |
| **Algo** | Algorithms in Jac |
| **vlm-research** | Vision Language Model experiments |
| **newsletter** | Jaseci newsletter |
| **jaseci-asplos-tutorial-2026** | ASPLOS 2026 tutorial |
| **take-home-ai-engineer** | AI engineer take-home assignment |
| **eecs-449-projects** | University course projects |
| **inr-codelabs** | Interactive codelabs |
| **gap-insurance-claim-agent-demo** | Insurance claim agent demo |
| **damage-assessment-models** | Damage assessment models |
| **jac-vision** | Vision-related project |
| **jac-mini-coder** | Mini code generation |
| **jac-load-test** | Load testing tools |
| **jac_ml_experiments** | ML experiments (empty repo) |
| **archived-jaseci** | Pre-rewrite Jaseci archive |
| **jaseci-programs** | Jaseci programs (empty repo) |
| **jaseci-llmdocs** | LLM docs tools |
| **playground** | Older playground |
| **this_is_not_jac** | Counter-example / comparison |
| **ZSB_grav_site** | Old grav-based site |

## 🚀 Recommended Hackathon Path

1. **Install Jac** → `jac --version` (already done)
2. **Run this_is_jac** → `cd reference/this_is_jac && jac start` (see what's possible)
3. **Read the tutorial** → `reference/jaseci_tutorial_code/`
4. **Pick a template** → `reference/jac-client-templates/` or `reference/jac-client-examples/`
5. **Study an app** → `reference/littleX/` or `reference/jaseci-blogs/`
6. **Add AI features** → `reference/Agentic-AI/` and `reference/jac-mcp-playground/`
7. **Build your app** → `jac create myapp && cd myapp && jac start`
