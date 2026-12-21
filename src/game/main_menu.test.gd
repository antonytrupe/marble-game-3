class_name MainMenuTest
extends GdUnitTestSuite


func test_style_button_hover_applies_shared_hover_and_focus_styles() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	main_menu.button_hover_style = StyleBoxFlat.new()
	var button: Button = auto_free(Button.new())

	main_menu._style_button_hover(button)

	assert_object(button.get_theme_stylebox("hover")).is_same(main_menu.button_hover_style)
	assert_object(button.get_theme_stylebox("focus")).is_same(main_menu.button_hover_style)
	assert_that(button.get_theme_color("font_hover_color")).is_equal(Color(0.82, 1.0, 0.96))


func test_debug_forwards_arguments_to_debug_signal() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	var received: Array[Array] = []
	Debug.debug.connect(func(args: Array) -> void: received.append(args), CONNECT_ONE_SHOT)

	main_menu.debug("main menu", 3)

	assert_that(received).is_equal([["main menu", 3]])