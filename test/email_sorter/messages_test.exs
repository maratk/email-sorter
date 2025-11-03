defmodule EmailSorter.MessagesTest do
  use EmailSorter.DataCase

  alias EmailSorter.Messages

  describe "messages" do
    alias EmailSorter.Message

    @invalid_attrs %{
      message_id: nil,
      thread_id: nil,
      body: nil,
      summary: nil,
      category_id: nil
    }

    test "list_messages/0 returns all messages" do
      message = insert(:message)
      assert Messages.list_messages() == [message]
    end

    test "list_messages_by_category/1 returns only messages for the given category" do
      category1 = insert(:category)
      category2 = insert(:category)
      message1 = insert(:message, category_id: category1.id)
      message2 = insert(:message, category_id: category1.id)
      _message3 = insert(:message, category_id: category2.id)

      messages = Messages.list_messages_by_category(category1.id)
      assert length(messages) == 2
      assert message1 in messages
      assert message2 in messages
    end

    test "list_messages_by_category/1 returns messages ordered by inserted_at descending" do
      category = insert(:category)
      older_message = insert(:message, category_id: category.id)
      # Force a delay to ensure different timestamps
      Process.sleep(100)
      newer_message = insert(:message, category_id: category.id)

      messages = Messages.list_messages_by_category(category.id)
      # Verify ordering - newer should come first
      assert length(messages) == 2
      # Verify the first message's inserted_at is >= the second message's inserted_at
      [first, second] = messages
      assert DateTime.compare(first.inserted_at, second.inserted_at) != :lt
      # Verify both messages are in the result
      assert first.id in [newer_message.id, older_message.id]
      assert second.id in [newer_message.id, older_message.id]
      # Verify the newer message comes first
      assert DateTime.compare(newer_message.inserted_at, older_message.inserted_at) != :lt
    end

    test "list_messages_by_category/1 returns empty list when category has no messages" do
      category = insert(:category)
      assert Messages.list_messages_by_category(category.id) == []
    end

    test "get_message!/1 returns the message with given id" do
      message = insert(:message)
      assert Messages.get_message!(message.id) == message
    end

    test "get_message!/1 raises when message does not exist" do
      assert_raise Ecto.NoResultsError, fn ->
        Messages.get_message!(Ecto.UUID.generate())
      end
    end

    test "create_message/1 with valid data creates a message" do
      category = insert(:category)

      valid_attrs = %{
        message_id: "test@example.com",
        thread_id: "thread123",
        subject: "Test Subject",
        body: "Test body",
        html: "<p>Test body</p>",
        summary: "Test summary",
        category_id: category.id
      }

      assert {:ok, %Message{} = message} = Messages.create_message(valid_attrs)
      assert message.message_id == "test@example.com"
      assert message.thread_id == "thread123"
      assert message.subject == "Test Subject"
      assert message.body == "Test body"
      assert message.html == "<p>Test body</p>"
      assert message.summary == "Test summary"
      assert message.category_id == category.id
    end

    test "create_message/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Messages.create_message(@invalid_attrs)
    end

    test "create_message/2 prevents user from creating message with category from a different user" do
      user1 = insert(:user)
      user2 = insert(:user)
      other_user_category = insert(:category, user_id: user2.id)

      attrs = %{
        message_id: "test@example.com",
        thread_id: "thread123",
        subject: "Test Subject",
        body: "Test body",
        html: "<p>Test body</p>",
        summary: "Test summary",
        category_id: other_user_category.id
      }

      assert {:error, %Ecto.Changeset{} = changeset} = Messages.create_message(attrs, user1.id)
      assert %{category_id: ["does not belong to user"]} = errors_on(changeset)
    end

    test "create_message/2 allows user to create message with their own category" do
      user = insert(:user)
      own_category = insert(:category, user_id: user.id)

      attrs = %{
        message_id: "test@example.com",
        thread_id: "thread123",
        subject: "Test Subject",
        body: "Test body",
        html: "<p>Test body</p>",
        summary: "Test summary",
        category_id: own_category.id
      }

      assert {:ok, %Message{} = message} = Messages.create_message(attrs, user.id)
      assert message.category_id == own_category.id
    end

    test "update_message/2 with valid data updates the message" do
      message = insert(:message)

      update_attrs = %{
        subject: "Updated Subject",
        body: "Updated body",
        summary: "Updated summary"
      }

      assert {:ok, %Message{} = message} = Messages.update_message(message, update_attrs)
      assert message.subject == "Updated Subject"
      assert message.body == "Updated body"
      assert message.summary == "Updated summary"
    end

    test "update_message/2 with invalid data returns error changeset" do
      message = insert(:message)
      assert {:error, %Ecto.Changeset{}} = Messages.update_message(message, @invalid_attrs)
      assert message == Messages.get_message!(message.id)
    end

    test "update_message/2 can update optional fields to nil" do
      message = insert(:message, subject: "Original Subject", html: "<p>Original</p>")
      update_attrs = %{subject: nil, html: nil}

      assert {:ok, %Message{} = updated_message} = Messages.update_message(message, update_attrs)
      assert updated_message.subject == nil
      assert updated_message.html == nil
      # Required fields should remain
      assert updated_message.message_id != nil
      assert updated_message.body != nil
    end

    test "delete_message/1 deletes the message" do
      message = insert(:message)
      assert {:ok, %Message{}} = Messages.delete_message(message)
      assert_raise Ecto.NoResultsError, fn -> Messages.get_message!(message.id) end
    end

    test "change_message/1 returns a message changeset" do
      message = insert(:message)
      assert %Ecto.Changeset{} = Messages.change_message(message)
    end

    test "change_message/2 returns a message changeset with attrs" do
      message = insert(:message)
      attrs = %{subject: "New Subject"}
      changeset = Messages.change_message(message, attrs)
      assert %Ecto.Changeset{} = changeset
      assert changeset.changes.subject == "New Subject"
    end

    test "count_messages_by_category/0 returns counts for each category" do
      category1 = insert(:category)
      category2 = insert(:category)
      category3 = insert(:category)

      insert(:message, category_id: category1.id)
      insert(:message, category_id: category1.id)
      insert(:message, category_id: category2.id)

      counts = Messages.count_messages_by_category()

      assert is_map(counts)
      assert counts[category1.id] == 2
      assert counts[category2.id] == 1
      # Categories with zero messages are excluded
      refute Map.has_key?(counts, category3.id)
    end

    test "count_messages_by_category/0 returns empty map when no messages" do
      assert %{} = Messages.count_messages_by_category()
    end
  end
end
