# Contributing to SJM Network Diagnostics

Thank you for your interest in contributing! This toolkit helps diagnose network connectivity issues with New Relic Synthetics Job Manager.

## Ways to Contribute

### 1. Report Issues
- Found a bug? Open an issue
- Documentation unclear? Let us know
- Have a use case we don't cover? Share it

### 2. Improve Documentation
- Fix typos or clarify explanations
- Add examples for new scenarios
- Translate documentation
- Create video tutorials

### 3. Add Monitor Scripts
- Create monitors for new use cases
- Improve existing monitor scripts
- Add better error handling or diagnostics

### 4. Enhance Diagnostic Tools
- Improve the diagnostic script
- Add new diagnostic checks
- Better error messages and suggestions

### 5. Support New Environments
- Kubernetes configurations
- Docker Swarm examples
- Cloud-specific scenarios (ECS, AKS, GKE)
- Alternative container runtimes

## Getting Started

1. **Fork the repository**
2. **Clone your fork**
   ```bash
   git clone https://github.com/YOUR_USERNAME/sjm-network-diagnostics.git
   cd sjm-network-diagnostics
   ```
3. **Create a branch**
   ```bash
   git checkout -b feature/your-feature-name
   ```
4. **Make your changes**
5. **Test your changes**
6. **Commit and push**
   ```bash
   git add .
   git commit -m "Description of changes"
   git push origin feature/your-feature-name
   ```
7. **Create a Pull Request**

## Guidelines

### Code Style
- **Monitor scripts**: Follow existing JavaScript style
- **Shell scripts**: Use shellcheck for validation
- **Documentation**: Use Markdown with clear headings
- **Comments**: Explain why, not just what

### Monitor Scripts
- Include clear comments explaining what's being tested
- Add error handling
- Provide meaningful console output
- Follow the pattern in existing monitors
- Test with actual SJM before submitting

### Documentation
- Use clear, concise language
- Include code examples
- Add command output examples where helpful
- Link to related docs
- Test all commands before documenting

### Testing
Before submitting:
- [ ] Test in clean environment
- [ ] Verify all commands work as documented
- [ ] Check all file paths are correct
- [ ] Ensure cross-references are valid
- [ ] Run through the getting started guide

## Pull Request Process

1. **Update documentation** if you're changing functionality
2. **Add examples** for new features
3. **Test thoroughly** in Docker environment
4. **Describe your changes** clearly in PR description
5. **Link to related issues** if applicable

### PR Template
```
## Description
Brief description of changes

## Type of Change
- [ ] Bug fix
- [ ] New feature
- [ ] Documentation update
- [ ] Performance improvement
- [ ] Code cleanup

## Testing
Describe how you tested

## Checklist
- [ ] Tested in Docker environment
- [ ] Documentation updated
- [ ] Examples added
- [ ] No breaking changes
```

## Project Structure

```
sjm-network-diagnostics/
├── docs/                   # User-facing documentation
├── monitors/               # Monitor scripts (organized by complexity)
├── scripts/                # Automation and diagnostic tools
├── config/                 # Configuration files and Docker setup
├── templates/              # Email and communication templates
└── test-servers/           # Test server implementations
```

### Adding New Content

**New Monitor Script:**
- Place in appropriate directory (basic/advanced/comprehensive)
- Include header comment explaining purpose
- Add to README.md under "Monitor Scripts" section
- Document any special requirements

**New Documentation:**
- Place in `docs/` directory
- Follow numbering convention if it's a guide
- Update README.md navigation
- Add cross-references to related docs

**New Diagnostic Tool:**
- Place in `scripts/` directory
- Make executable (`chmod +x`)
- Add usage documentation in script header
- Update README.md

## Common Contributions

### Adding a New Scenario

1. Create documentation in `docs/05-ADVANCED-SCENARIOS.md`
2. Add example configuration if needed
3. Create test monitor if applicable
4. Update README.md with use case

### Fixing a Bug

1. Identify the issue
2. Create test case that reproduces it
3. Fix the bug
4. Verify fix works
5. Add test or documentation to prevent regression

### Improving Error Messages

1. Identify unclear error or message
2. Propose clearer wording
3. Add diagnostic suggestions
4. Update relevant documentation

## Code of Conduct

### Our Standards
- Be respectful and inclusive
- Welcome newcomers
- Focus on constructive feedback
- Help others learn

### Unacceptable Behavior
- Harassment or discrimination
- Trolling or insulting comments
- Personal attacks
- Publishing others' private information

## Questions?

- **Usage questions:** Open a GitHub issue
- **Bug reports:** Open a GitHub issue with details
- **Feature requests:** Open a GitHub issue for discussion
- **Security issues:** Report privately (see SECURITY.md if available)

## Recognition

Contributors will be recognized in:
- README.md acknowledgments section
- Git commit history
- Release notes for significant contributions

## License

By contributing, you agree that your contributions will be licensed under the same license as the project (MIT License).

---

Thank you for helping make SJM network diagnostics better for everyone!
