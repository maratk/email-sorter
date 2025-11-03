defmodule EmailSorter.Factory do
  @moduledoc """
  ExMachina factories for test data.
  """
  use ExMachina.Ecto, repo: EmailSorter.Repo

  alias EmailSorter.User
  alias EmailSorter.Categories.Category
  alias EmailSorter.Message

  def user_factory do
    %User{
      email: sequence(:email, &"user#{&1}@example.com"),
      access_token: sequence(:access_token, &"access_token_#{&1}"),
      refresh_token: sequence(:refresh_token, &"refresh_token_#{&1}"),
      token_expires_at: DateTime.utc_now() |> DateTime.add(3600, :second)
    }
  end

  def category_factory(attrs \\ %{}) do
    user_id =
      if attrs[:without_user] do
        nil
      else
        Map.get(attrs, :user_id, insert(:user).id)
      end

    %Category{
      name: sequence(:name, &"Category #{&1}"),
      description: "some description",
      user_id: user_id
    }
  end

  def message_factory do
    %Message{
      message_id: sequence(:message_id, &"msg#{&1}@gmail.com"),
      thread_id: sequence(:thread_id, &"thread#{&1}"),
      subject: "Test Subject",
      body: "Test message body",
      html: "<p>Test message body</p>",
      summary: "Test summary",
      category_id: insert(:category).id
    }
  end
end
