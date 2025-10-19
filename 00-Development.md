# Elixir Demo Application

# Goal

To make a demo application to show Elixir's features:

  * distributed actor architecture
  * easy scale up and down by adding and removing nodes
  * zero downtime upgrades
  * runtime debugging
  * metrics and traces
  
# How to Work

This is also an execise in how to vibe code.  I'm thinking of treating
AI like a junior developer that I'll work with from high level design
and requirements docs to actual implementation. This approach is inspired by
the [Vibe-Weaving 1001: Multithreaded Vibe-Coding](https://liminalwarmth.substack.com/p/vibe-weaving-1001-multithreaded-vibe) methodology.

Some questions I have are:
  * How do I prompt AI to give me the kind of development interation
    and code quality I like?  I want the briefest code, and well tested.
  * The process I'm trying is to iterate in steps like:
    1. seed high level requirememnts docs
    2. discuss them with AI
    3. have AI implememnt the feature and update the design docs
    4. test
    5. repeat.
  * Is this the right structture of files to use?  What other processes can work?

Let's work with AI as a coding partner, discussing and critiquing
alternatves before deciding to proceed.  The fundamental design of
this project is in these high-level documents:

  * README.md - High level summary for github
  * 00-Development.md - High level goals, how to work together, design style
  * 01-Application.md - Description of the Application itself
  * 02-Roadmap.md - Next steps to implement
  * ChangeLog.md - Record of completed changes and improvements
  * 03-Design.md - System architecture and design decisions
  * 04-Usage.md - How to perform tasks like adding, removing nodes,
      debugging, plotting metrics
  * 05-Testing.md
  * agents.md - Guidelines for AI collaboration based on the [Vibe-Weaving approach](https://liminalwarmth.substack.com/p/vibe-weaving-1001-multithreaded-vibe)

AI can read the existing documents, take a project prompt, propose
changes to them, then write the code.  Discuss changes first, propose
alterlatives before writing code.

Code should be minimal.  The shorter the better.

All code must be covered by tests.

# Guidelines

This application should be all Elixir in docker containers.

The metrics can be Grafana.

All operations should be scripted, prefereably in a Makefile with targets like:

  * make build - check for and install prerequisites
  * make start, stop - start and stop the main application
  * make scaleup, scaledown - add and remove nodes to a running application
  * make debug - start a debugging session in a running session
  * make metrics - open a window or browser displaying metrics
