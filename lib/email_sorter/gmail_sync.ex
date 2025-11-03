defmodule EmailSorter.GmailSync do
  @moduledoc """
  Handles the business logic for synchronizing Gmail messages.
  This module is responsible for fetching, processing, and saving messages.
  """

  @batch_size 10

  require Logger

  alias EmailSorter.Google.EmailClient
  alias EmailSorter.MessageSorter
  alias EmailSorter.Messages
  alias EmailSorter.Users
  alias EmailSorter.GmailAuth
  alias EmailSorter.Repo
  alias EmailSorter.Message

  @doc """
  Fetches and processes messages for all users with valid tokens.
  """
  def sync_all_users do
    users = Users.list_users_with_tokens()

    Enum.each(users, fn user ->
      case sync_user_messages(user) do
        {:ok, count} ->
          Logger.info("Fetched #{count} messages for user #{user.email}")

        {:error, reason} ->
          Logger.error("Failed to fetch messages for user #{user.email}: #{inspect(reason)}")
      end
    end)
  end

  @doc """
  Fetches and processes messages for a single user.
  Returns {:ok, count} on success or {:error, reason} on failure.
  """
  def sync_user_messages(user) do
    with {:ok, access_token} <- get_valid_access_token(user),
         {:ok, messages} <- fetch_and_extract_messages(access_token) do
      process_messages(user, messages)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp get_valid_access_token(user) do
    cond do
      is_token_valid?(user) ->
        {:ok, user.access_token}

      not is_nil(user.refresh_token) ->
        refresh_user_token(user)

      true ->
        {:error, "No valid access token or refresh token available"}
    end
  end

  defp is_token_valid?(user) do
    cond do
      is_nil(user.access_token) ->
        false

      is_nil(user.token_expires_at) ->
        true

      true ->
        DateTime.compare(user.token_expires_at, DateTime.utc_now()) == :gt
    end
  end

  defp refresh_user_token(user) do
    case GmailAuth.refresh_access_token(user.refresh_token) do
      {:ok, token_data} ->
        expires_in = token_data["expires_in"]
        access_token = token_data["access_token"]

        case Users.update_user_tokens(user, access_token, nil, expires_in) do
          {:ok, _updated_user} ->
            Logger.info("Refreshed token for user #{user.email}")
            {:ok, access_token}

          {:error, changeset} ->
            Logger.error("Failed to update user tokens: #{inspect(changeset)}")
            {:error, "Failed to update user tokens"}
        end

      {:error, reason} ->
        Logger.error("Failed to refresh token for user #{user.email}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp fetch_and_extract_messages(access_token) do
    case EmailClient.list_unread_messages(access_token) do
      {:ok, %{messages: messages}} when is_list(messages) ->
        {:ok, Enum.take(messages, @batch_size)}

      {:ok, _response} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp process_messages(_user, []) do
    {:ok, 0}
  end

  defp process_messages(user, messages) do
    Enum.each(messages, fn message_summary ->
      process_individual_message(user, message_summary)
    end)

    {:ok, length(messages)}
  end

  defp process_individual_message(user, %{id: message_id}) do
    with {:ok, access_token} <- get_valid_access_token(user),
         {:ok, gmail_message} <- EmailClient.get_message(access_token, message_id),
         {:ok, processed_message} <- MessageSorter.process(gmail_message, user.id),
         {:ok, save_result} <- save_message(processed_message, user.id) do
      _ = archive_message(access_token, message_id)

      Logger.info("Processed message #{message_id} for user #{user.email}")
      Logger.info("Created message: #{inspect(save_result)}")
      :ok
    else
      {:error, reason} ->
        Logger.error("Failed to process message #{message_id}: #{inspect(reason)}")
        :error
    end
  end

  defp archive_message(access_token, message_id) do
    case EmailClient.archive_message(access_token, message_id) do
      {:ok, _archived_message} ->
        Logger.info("Archived message #{message_id}")

      {:error, reason} ->
        Logger.error("Failed to archive message #{message_id}: #{inspect(reason)}")
    end
  end

  defp save_message(%Message{} = processed_message, user_id) do
    # Check if message already exists
    case get_existing_message(processed_message.message_id) do
      nil ->
        # Create new message - convert struct to map
        message_attrs = %{
          message_id: processed_message.message_id,
          thread_id: processed_message.thread_id,
          subject: processed_message.subject,
          body: processed_message.body,
          html: processed_message.html,
          summary: processed_message.summary,
          category_id: processed_message.category_id,
          unsubscribe_links: processed_message.unsubscribe_links
        }

        Messages.create_message(message_attrs, user_id)

      _existing ->
        {:ok, :already_exists}
    end
  end

  defp get_existing_message(message_id) do
    Repo.get_by(Message, message_id: message_id)
  end
end
