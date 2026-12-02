extends GutTest
## CI gate: the real data/ folder must be free of problems.


func test_real_content_has_no_problems() -> void:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir("res://data")
	var problems: Array[String] = reg.validate()
	assert_eq(problems.size(), 0, "\n".join(problems))
