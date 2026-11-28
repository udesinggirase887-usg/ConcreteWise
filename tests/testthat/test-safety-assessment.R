root <- getwd()
if(!file.exists(file.path(root,"R","validate_inputs.R")))
  root <- normalizePath(file.path(root,"../.."),mustWork=TRUE)
source(file.path(root,"R","safety_assessment.R"))
test_that("screening categories follow lower and upper interval bounds", {
  expect_equal(assess_target(32,45,30)$code,"screen_pass")
  expect_equal(assess_target(28,42,30)$code,"borderline")
  expect_equal(assess_target(20,28,30)$code,"below_target")
})
test_that("invalid intervals are rejected", {
  expect_error(assess_target(40,30,35))
})
