# Smoke test: the program runs and prints its greeting. Replace or add to it as the code grows.
add_test(NAME greeting COMMAND PROJECT_NAME)
set_tests_properties(greeting PROPERTIES PASS_REGULAR_EXPRESSION "Hello from")
