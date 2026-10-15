module Admin
  class StatisticsController < BaseController
    def menu
    end

    def index
      @days = params[:days].to_i
      @days = 30 unless [7, 30, 90].include?(@days)
      @since = (@days - 1).days.ago.beginning_of_day
      @metric = params[:metric] == "likes" ? "likes" : "views"
      @metric_title = @metric == "likes" ? "Лайки по товарам" : "Открытия по товарам"
      views = (@metric == "likes" ? ProductLike : ProductView).where(product_id: current_store.products.select(:id), created_at: @since..Time.current)
      @total_views = views.count
      @visitors = views.distinct.count(:visitor_key)
      counts = views.group(:product_id).count
      unique_counts = views.group(:product_id).distinct.count(:visitor_key)
      @rows = current_store.products.where.not(status: :draft).map do |product|
        { product: product, views: counts.fetch(product.id, 0), visitors: unique_counts.fetch(product.id, 0) }
      end.sort_by { |row| [-row[:views], row[:product].name] }
      @max_views = [@rows.map { |row| row[:views] }.max.to_i, 1].max
      @viewed_products = @rows.count { |row| row[:views].positive? }
    end
  end
end
