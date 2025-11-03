defmodule EmailSorter.MessageSorterProcessTest do
  use EmailSorter.DataCase, async: false

  alias EmailSorter.MessageSorter

  describe "process/2" do
    test "returns error when body extraction fails" do
      invalid_message = %{invalid: "format"}
      user = insert(:user)

      assert {:error, "Unable to extract message body: unsupported format"} =
               MessageSorter.process(invalid_message, user.id)
    end

    # Note: Full testing of process/1 would require:
    # 1. Mocking OpenAISorter.categorize_email/1
    # 2. Mocking OpenAISorter.summarize_email/1
    # 3. Having a category with the name returned by categorization
    #
    # Consider using Mox or similar for comprehensive testing
  end
end
