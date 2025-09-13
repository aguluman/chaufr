# Chaufr Coding Style Guidelines

## Language & Paradigm

**OCaml** - Emphasizing functional programming principles with occasional imperative code where pragmatic.

## Core Principles

### 1. Functional Style First
- Prefer **pure functions** and **immutable data**
- Use `let` bindings and pattern matching extensively
- Minimize side effects; isolate I/O operations
- Leverage higher-order functions (`List.map`, `Option.map`, pipe operators)

### 2. Immutable Data Structures
- Define types using **records** with immutable fields
- Use **variant types** for state and status representation
- Avoid mutable references unless performance-critical
- Create new instances rather than modifying existing ones

### 3. Type-Driven Development
- **Types first** - design data structures before implementation
- Use `@@deriving` annotations (`show`, `yojson`) for automatic serialization
- Leverage the type system to prevent runtime errors
- Make illegal states unrepresentable through careful type design

### 4. Extension Functions & Modularity
- Use **module functors** for reusable components (`MakeComponent`)
- Create extension modules for domain-specific operations
- Apply **composition over inheritance**
- Prefer small, focused modules with clear interfaces

## Code Structure

### Module Organization
```ocaml
(* Clear module signatures *)
module type COMPONENT = sig
  type data
  val node : data -> node
end

(* Functional composition *)
let html = to_string % node
let node_with_tag ~tag data = tag [C.node data]
```

### Data Modeling
```ocaml
(* Immutable records with clear types *)
type status = Requested | Accepted | Completed [@@deriving show, yojson]

type t = {
  id : int option;
  user_id : int;
  status : status;
} [@@deriving show, yojson]
```

### Error Handling
- Use `Result` types for fallible operations
- Pattern match on `Option` types explicitly
- Avoid exceptions in business logic; prefer explicit error types

### Formatting
- Use `.ocamlformat` profile: `default`
- Break cases: `fit-or-vertical`
- Type declarations: `sparse`
- Place documentation comments `before` definitions

## Dependencies & Libraries
- **Dream** for web framework
- **Caqti** for database operations with prepared statements
- **TyXML/Pure_html** for type-safe HTML generation  
- **Lwt** for asynchronous operations
- **Yojson** with `ppx_deriving` for JSON serialization

## Performance Considerations
- Use `lwt` for non-blocking I/O operations
- Prefer `List.rev_map` + `List.rev` for large list transformations
- Use connection pooling for database operations
- Cache expensive computations when appropriate

These guidelines ensure maintainable, type-safe, and performant OCaml code aligned with functional programming best practices.
