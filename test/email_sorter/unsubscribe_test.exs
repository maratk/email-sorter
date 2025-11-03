defmodule EmailSorter.UnsubscribeTest do
  use ExUnit.Case, async: false

  alias EmailSorter.Unsubscribe

  describe "unsubscribe/1" do
    test "returns error for non-list input" do
      assert {:error, "Invalid unsubscribe links: must be a list"} =
               Unsubscribe.unsubscribe("not-a-list")
    end

    test "returns error for nil input" do
      assert {:error, "Invalid unsubscribe links: must be a list"} =
               Unsubscribe.unsubscribe(nil)
    end

    test "handles empty list" do
      assert {:ok, %{success: 0, failed: 0, errors: []}} =
               Unsubscribe.unsubscribe([])
    end

    # Note: Testing actual HTTP requests would require:
    # 1. Bypass or HTTPoison mocking
    # 2. Or integration tests with real endpoints
    #
    # For now, we test the structure and error handling
  end
end
