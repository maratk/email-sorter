defmodule EmailSorter.Unsubscribe do
  @moduledoc """
  Handles unsubscribing from email lists by sending HTTP requests to unsubscribe links.
  """

  require Logger

  @doc """
  Sends unsubscribe requests to all provided unsubscribe links.

  ## Parameters

    - `unsubscribe_links` - A list of unsubscribe URLs

  ## Returns

    - `{:ok, results}` - A tuple with `:ok` and a map of results
    - `{:error, reason}` - On failure

  ## Examples

      iex> unsubscribe(["https://example.com/unsubscribe"])
      {:ok, %{success: 1, failed: 0, errors: []}}
  """
  def unsubscribe(unsubscribe_links) when is_list(unsubscribe_links) do
    results =
      unsubscribe_links
      |> Task.async_stream(
        fn url -> process_unsubscribe(url) end,
        max_concurrency: 5,
        timeout: 30_000,
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    success_count = Enum.count(results, fn {:ok, {status, _}} -> status == :success end)
    failed_count = length(unsubscribe_links) - success_count

    errors =
      results
      |> Enum.filter(fn {:ok, {status, _}} -> status == :error end)
      |> Enum.map(fn {:ok, {_, error}} -> error end)

    {:ok, %{success: success_count, failed: failed_count, errors: errors}}
  end

  def unsubscribe(_), do: {:error, "Invalid unsubscribe links: must be a list"}

  defp process_unsubscribe(url) do
    case do_unsubscribe_request(url) do
      {:ok, _response} ->
        Logger.info("Successfully unsubscribed from #{url}")
        {:success, url}

      {:error, reason} ->
        Logger.error("Failed to unsubscribe from #{url}: #{inspect(reason)}")
        {:error, %{url: url, reason: reason}}
    end
  rescue
    e ->
      Logger.error("Exception while unsubscribing from #{url}: #{inspect(e)}")
      {:error, %{url: url, reason: Exception.message(e)}}
  end

  defp do_unsubscribe_request(url) do
    # Most unsubscribe links require GET requests
    # Some may require POST, but we start with GET as it's most common
    result =
      Req.get(url,
        retry: :transient,
        max_redirects: 5,
        connect_options: [timeout: 10_000],
        receive_timeout: 10_000,
        # Set user agent to look like a browser
        headers: [
          {"User-Agent", "Mozilla/5.0 (compatible; EmailSorter/1.0)"}
        ]
      )

    case result do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        {:ok, :success}

      {:ok, %Req.Response{status: status}} ->
        {:error, "HTTP #{status}"}

      {:error, reason} ->
        {:error, inspect(reason)}
    end
  rescue
    e -> {:error, Exception.message(e)}
  end
end
