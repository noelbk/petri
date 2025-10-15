# AI Collaboration Guidelines

This document outlines how we'll collaborate with AI agents on this Elixir demo project, inspired by the [Vibe-Weaving 1001: Multithreaded Vibe-Coding](https://liminalwarmth.substack.com/p/vibe-weaving-1001-multithreaded-vibe) approach.

## Project Setup

For our Elixir demo application, we'll establish these foundational elements:

1. **Clear Project Structure**: Organized around Elixir's OTP principles and distributed architecture
2. **Comprehensive Documentation**: Including high-level overviews and specific implementation details
3. **Consistent Coding Standards**: Emphasizing minimal, well-tested code

## Specialized Agent Roles

We'll work with AI in these specialized capacities:

### code-reviewer
- Ensures code follows Elixir best practices
- Verifies proper OTP design patterns
- Checks for test coverage
- Confirms code is minimal and efficient

### plan-designer
- Helps develop detailed requirements from high-level concepts
- Proposes architecture for new features
- Ensures alignment with distributed system principles

### debugger
- Assists with troubleshooting runtime issues
- Helps analyze system behavior across distributed nodes
- Suggests monitoring and observability improvements

### docs-expert
- Maintains clear, up-to-date documentation
- Ensures documentation reflects actual implementation
- Creates usage examples for complex features

## Workflow Guidelines

1. **Start with Clear Requirements**: Provide specific, detailed requests rather than vague instructions
   - Bad: "Add node scaling"
   - Better: "Implement a mechanism to dynamically add new nodes to the running cluster, ensuring existing connections are maintained and state is properly synchronized"

2. **Reduce Scope**: Break complex features into smaller, manageable tasks

3. **Iterative Development**: Follow the process outlined in 00-Intro.md:
   - Seed high-level requirements
   - Discuss with AI
   - Implement features and update design docs
   - Test
   - Repeat

4. **Automation First**: Ensure all operations can be scripted and automated via the Makefile

5. **Test Everything**: All code must have comprehensive tests, especially for distributed features

## Rules for AI Agents

1. **Code should be minimal**: Prefer the briefest implementation that meets requirements

2. **Follow Elixir best practices**: Embrace functional programming and OTP principles

3. **Design for distribution**: All components should work in a distributed environment

4. **Prioritize testability**: Code should be structured to facilitate thorough testing

5. **Document as you go**: Update relevant documentation with each implementation

## References

- [Vibe-Weaving 1001: Multithreaded Vibe-Coding](https://liminalwarmth.substack.com/p/vibe-weaving-1001-multithreaded-vibe) - Article on effective AI collaboration
- [Elixir Documentation](https://elixir-lang.org/docs.html)
- [OTP Design Principles](https://www.erlang.org/doc/design_principles/users_guide.html)
