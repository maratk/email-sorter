defmodule EmailSorter.OpenAISorter do
  alias OpenaiEx.ChatCompletion
  alias OpenaiEx

  # @categories [
  #   %{
  #     name: "Work",
  #     description:
  #       "Professional emails related to work, business, meetings, projects, and career matters"
  #   },
  #   %{
  #     name: "Personal",
  #     description:
  #       "Personal emails from family, friends, personal correspondence, and non-business matters"
  #   },
  #   %{
  #     name: "Promotions",
  #     description:
  #       "Marketing emails, advertisements, sales offers, newsletters from brands, and promotional content"
  #   },
  #   %{
  #     name: "Social",
  #     description:
  #       "Social media notifications, event invitations, community updates, and social network communications"
  #   },
  #   %{
  #     name: "Spam",
  #     description:
  #       "Unwanted emails, junk mail, phishing attempts, scams, and suspicious or unsolicited messages"
  #   }
  # ]

  def categorize_email(email_text, categories) do
    categories_text =
      categories
      |> Enum.map(fn category -> "- #{category.name}: #{category.description}" end)
      |> Enum.join("\n")

    prompt = """
    You are an email sorting assistant. Categorize the following email into one of these categories:

    #{categories_text}

    Email:
    #{email_text}

    Respond only with the single category name.
    """

    try do
      openai_client = get_openai_client()

      response =
        ChatCompletion.create(openai_client, %{
          model: "gpt-4o-mini",
          messages: [%{role: "user", content: prompt}],
          max_tokens: 10
        })

      case parse_category_from_response(response) do
        {:error, reason} -> {:error, reason}
        category -> category
      end
    rescue
      e ->
        {:error, "Failed to categorize email: #{Exception.message(e)}"}
    end
  end

  def summarize_email(email_text) do
    prompt = """
    You are an email summarizer. Summarize the following email into a concise and informative summary.

    Email:
    #{email_text}

    Respond only with the summary.
    """

    try do
      openai_client = get_openai_client()

      response =
        ChatCompletion.create(openai_client, %{
          model: "gpt-4o-mini",
          messages: [%{role: "user", content: prompt}],
          max_tokens: 200
        })

      case parse_summary_from_response(response) do
        {:error, reason} -> {:error, reason}
        summary -> summary
      end
    rescue
      e ->
        {:error, "Failed to summarize email: #{Exception.message(e)}"}
    end
  end

  defp parse_summary_from_response(%{"choices" => [%{"message" => %{"content" => content}} | _]}) do
    content
    |> String.trim()
  end

  defp parse_summary_from_response(%{"choices" => []}) do
    {:error, "No choices returned from OpenAI API"}
  end

  defp parse_summary_from_response(_) do
    {:error, "Unexpected response format from OpenAI API"}
  end

  defp get_openai_client do
    api_key =
      System.get_env("OPENAI_API_KEY") ||
        raise """
        OPENAI_API_KEY environment variable is required.
        Get it from: https://platform.openai.com/api-keys
        """

    OpenaiEx.new(api_key)
  end

  defp parse_category_from_response(%{"choices" => [%{"message" => %{"content" => content}} | _]}) do
    content
    |> String.trim()
  end

  defp parse_category_from_response(%{"choices" => []}) do
    {:error, "No choices returned from OpenAI API"}
  end

  defp parse_category_from_response(_) do
    {:error, "Unexpected response format from OpenAI API"}
  end
end
