defmodule EmailSorter.OpenAISorterTest do
  use EmailSorter.DataCase, async: false

  alias EmailSorter.OpenAISorter
  import EmailSorter.Factory

  # Note: These tests would require:
  # 1. A valid OPENAI_API_KEY (not recommended for unit tests)
  # 2. A mocking library like Mox to mock the OpenAI API
  # 3. Integration tests that actually call OpenAI API
  #
  # For now, we test the structure and error handling paths.

  describe "categorize_email/2" do
    setup do
      # Create some categories for testing
      category1 = insert(:category, name: "Work", description: "Work emails")
      category2 = insert(:category, name: "Personal", description: "Personal emails")

      %{category1: category1, category2: category2}
    end

    test "requires OPENAI_API_KEY environment variable", %{
      category1: category1,
      category2: category2
    } do
      original_key = System.get_env("OPENAI_API_KEY")

      try do
        System.delete_env("OPENAI_API_KEY")

        result = OpenAISorter.categorize_email("Test email body", [category1, category2])
        assert {:error, reason} = result
        assert reason =~ ~r/OPENAI_API_KEY/
      after
        if original_key do
          System.put_env("OPENAI_API_KEY", original_key)
        end
      end
    end

    # Note: Actual categorization tests would require:
    # - Valid API key (for integration tests)
    # - Or mocking OpenaiEx.ChatCompletion.create/2
  end

  describe "summarize_email/1" do
    test "requires OPENAI_API_KEY environment variable" do
      original_key = System.get_env("OPENAI_API_KEY")

      try do
        System.delete_env("OPENAI_API_KEY")

        result = OpenAISorter.summarize_email("Test email body")
        assert {:error, reason} = result
        assert reason =~ ~r/OPENAI_API_KEY/
      after
        if original_key do
          System.put_env("OPENAI_API_KEY", original_key)
        end
      end
    end

    # Note: Actual summarization tests would require:
    # - Valid API key (for integration tests)
    # - Or mocking OpenaiEx.ChatCompletion.create/2
  end
end
